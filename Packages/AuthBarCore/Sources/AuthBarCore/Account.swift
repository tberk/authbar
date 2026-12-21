import Foundation

/// Non-secret account metadata. The secret itself never lives in this type;
/// it stays in the Keychain and is fetched only while a code is computed.
public struct Account: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var issuer: String
    public var name: String
    public var parameters: OTPParameters
    public var isPinned: Bool
    /// Place in the unpinned list. A pinned account keeps it, so unpinning
    /// puts the account back where it was.
    public var sortIndex: Int
    /// Place among pinned accounts. Accounts pinned before this existed have
    /// none and fall back to `sortIndex`.
    public var pinIndex: Int?

    public init(id: UUID = UUID(), issuer: String, name: String, parameters: OTPParameters = .standard,
                isPinned: Bool = false, sortIndex: Int = 0, pinIndex: Int? = nil) {
        self.id = id
        self.issuer = issuer
        self.name = name
        self.parameters = parameters
        self.isPinned = isPinned
        self.sortIndex = sortIndex
        self.pinIndex = pinIndex
    }

    public var displayTitle: String { issuer.isEmpty ? name : issuer }
    public var displaySubtitle: String { issuer.isEmpty ? "" : name }
}

/// An account parsed from a QR code or manual entry, not yet saved.
public struct ImportCandidate: Identifiable, Sendable {
    public let id = UUID()
    public var issuer: String
    public var name: String
    public var parameters: OTPParameters
    /// Only AuthBar backups carry pin state; other sources import unpinned.
    public var isPinned: Bool
    /// Relative position before pinning. Older backups only carried visible order.
    public internal(set) var homeOrder: UInt64?
    public let secret: SensitiveBytes

    public init(issuer: String, name: String, parameters: OTPParameters, secret: SensitiveBytes,
                isPinned: Bool = false) {
        self.issuer = issuer.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.parameters = parameters
        self.isPinned = isPinned
        self.secret = secret
    }

    /// Different code settings must survive a transfer even if the labels and key match.
    public func isDuplicate(of other: ImportCandidate) -> Bool {
        matches(issuer: other.issuer, name: other.name, parameters: other.parameters)
            && (secret === other.secret || secret.isEqual(to: other.secret))
    }

    public func matches(issuer: String, name: String, parameters: OTPParameters) -> Bool {
        matchKey == ImportMatchKey(issuer: issuer, name: name, parameters: parameters)
    }

    var matchKey: ImportMatchKey {
        ImportMatchKey(issuer: issuer, name: name, parameters: parameters)
    }
}

/// A saved account together with its secret, assembled only while exporting.
/// The exporter wipes the secret when it is done.
public struct ExportEntry: Sendable {
    public let account: Account
    public let secret: SensitiveBytes

    public init(account: Account, secret: SensitiveBytes) {
        self.account = account
        self.secret = secret
    }
}

/// An entry that was found but cannot be imported or exported, reported to the user.
public struct ImportIssue: Identifiable, Hashable, Sendable, Error {
    /// Why the entry was left out. The app turns each case into a sentence in
    /// the user's language; nothing here is shown as it is.
    public enum Reason: Hashable, Sendable {
        /// Counter-based (HOTP) rather than time-based.
        case counterBased
        case unknownType
        case md5Algorithm
        case unknownAlgorithm
        case unsupportedDigits
        case unsupportedDigitsOrPeriod
        case missingSecret
        /// A Google Authenticator export only carries 30-second codes.
        case periodNotExportable(seconds: Int)
        case tooLargeForQR
    }

    public let id = UUID()
    /// "Issuer (name)", or whichever of the two the entry has. Empty for an
    /// entry with neither.
    public let label: String
    public let reason: Reason

    public init(label: String, reason: Reason) {
        self.label = label
        self.reason = reason
    }

    /// The label for an entry with this issuer and account name.
    static func label(issuer: String, name: String) -> String {
        if issuer.isEmpty { return name }
        return name.isEmpty ? issuer : "\(issuer) (\(name))"
    }
}
