import AuthBarCore
import Foundation

// AuthBarCore reports what went wrong as plain cases and carries no text for
// people to read. These extensions word each case in the user's language.
//
// `@retroactive`: the error types and `LocalizedError` both come from outside
// this target. AuthBarCore is this project's own package and leaves the
// conformance to the app, so the two can never collide.

extension Backup.Error: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .tooLarge:
            String(localized: "The backup exceeds the 4 MB limit.")
        case .notABackup:
            String(localized: "This file isn’t an AuthBar backup.")
        case .unsupportedVersion:
            String(localized: "This backup was made by a newer version of AuthBar. Update AuthBar to import it.")
        case .wrongPassphraseOrDamaged:
            String(localized: "The passphrase is wrong, or the backup file is damaged.")
        case .invalidContents:
            String(localized: "The backup file is damaged.")
        case .passphraseTooShort:
            String(localized: "Use a passphrase of at least \(Backup.minimumPassphraseLength) characters.")
        case .keyDerivationFailed:
            String(localized: "The backup could not be encrypted.")
        }
    }
}

extension GoogleMigration.Error: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .transferTooLarge:
            String(localized: "These accounts are too large for one QR transfer. Use an encrypted backup instead.")
        case .notMigrationURI:
            String(localized: "This QR code is not a Google Authenticator export.")
        case .invalidPayload:
            String(localized: "The export QR code could not be read. Try scanning it again.")
        }
    }
}

extension OTPAuthURI.Error: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .notOTPAuth:
            String(localized: "This QR code is not an authenticator setup code.")
        case .unsupportedType(let type) where type.lowercased() == "hotp":
            ImportIssue.Reason.counterBased.message
        case .unsupportedType(let type):
            String(localized: "Unsupported OTP type “\(type)”.")
        case .missingSecret:
            String(localized: "The setup code has no secret key.")
        case .invalidSecret:
            String(localized: "The secret key is not valid Base32.")
        case .unsupportedAlgorithm(let algorithm):
            String(localized: "Unsupported algorithm “\(algorithm)”.")
        case .invalidDigits:
            String(localized: "Only 6- or 8-digit codes are supported.")
        case .invalidPeriod:
            String(localized: "The code period is out of range.")
        }
    }
}

extension ImportIssue {
    /// The entry's label, or a stand-in for an entry with no issuer and no name.
    var displayLabel: String {
        label.isEmpty ? String(localized: "Unnamed account") : label
    }
}

extension ImportIssue.Reason {
    /// Why the entry was left out, as a sentence.
    var message: String {
        switch self {
        case .counterBased:
            String(localized: "Counter-based (HOTP) accounts are not supported.")
        case .unknownType:
            String(localized: "Unknown OTP type.")
        case .md5Algorithm:
            String(localized: "MD5-based codes are not supported.")
        case .unknownAlgorithm:
            String(localized: "Unknown algorithm.")
        case .unsupportedDigits:
            String(localized: "Unsupported number of digits.")
        case .unsupportedDigitsOrPeriod:
            String(localized: "Unsupported number of digits or code period.")
        case .missingSecret:
            String(localized: "The account has no secret key.")
        case .tooLargeForQR:
            String(localized: "This account is too large for a QR code.")
        case .periodNotExportable(let seconds):
            String(localized: "Uses a \(seconds)-second period, which Google Authenticator exports can’t carry.")
        }
    }
}
