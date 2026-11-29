import Foundation

/// Non-secret account metadata. The secret itself never lives in this type;
/// it stays in the Keychain and is fetched only while a code is computed.
public struct Account: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var issuer: String
    public var name: String
    public var parameters: OTPParameters
    public var isPinned: Bool
    public var sortIndex: Int

    public init(id: UUID = UUID(), issuer: String, name: String, parameters: OTPParameters = .standard,
                isPinned: Bool = false, sortIndex: Int = 0) {
        self.id = id
        self.issuer = issuer
        self.name = name
        self.parameters = parameters
        self.isPinned = isPinned
        self.sortIndex = sortIndex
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
    public let secret: SensitiveBytes

    public init(issuer: String, name: String, parameters: OTPParameters, secret: SensitiveBytes) {
        self.issuer = issuer.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.parameters = parameters
        self.secret = secret
    }

    /// Same issuer + account name (case-insensitive) and same secret.
    public func isDuplicate(of other: ImportCandidate) -> Bool {
        hasSameLabel(issuer: other.issuer, name: other.name) && secret.isEqual(to: other.secret)
    }

    public func hasSameLabel(issuer: String, name: String) -> Bool {
        self.issuer.caseInsensitiveCompare(issuer) == .orderedSame
            && self.name.caseInsensitiveCompare(name) == .orderedSame
    }
}

/// An entry that was found but cannot be imported, reported to the user.
public struct ImportIssue: Identifiable, Hashable, Sendable, Error {
    public let id = UUID()
    public let label: String
    public let reason: String

    public init(label: String, reason: String) {
        self.label = label
        self.reason = reason
    }
}
