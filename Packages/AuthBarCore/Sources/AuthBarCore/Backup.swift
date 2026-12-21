import CommonCrypto
import CryptoKit
import Foundation

/// AuthBar's encrypted backup file (`.authbar`).
///
/// The file is a small JSON envelope (no secrets) around an AES-256-GCM sealed
/// box. The key is derived from the user's passphrase with PBKDF2-HMAC-SHA256.
/// The envelope fields are bound to the ciphertext as additional authenticated
/// data, so changing the iteration count or salt makes decryption fail.
///
/// The plaintext is a protobuf message built in a wipeable byte buffer, so
/// secrets never pass through Swift `String`s:
///
///     Backup { repeated Entry entries = 1; }
///     Entry  { bytes secret = 1; string issuer = 2; string name = 3;
///              uint32 algorithm = 4 (1 SHA1, 2 SHA256, 3 SHA512);
///              uint32 digits = 5; uint32 period = 6; bool pinned = 7;
///              optional uint64 home_order = 8; }
///
/// Entries are written in the user's list order. Version 1 of this format must
/// stay importable by every later AuthBar release.
public enum Backup {
    public static let fileExtension = "authbar"
    public static let maxFileSize = 4 * 1024 * 1024
    public static let formatVersion = 1
    public static let defaultIterations = 1_000_000
    /// Accepted when reading. The lower bound stops a doctored file from
    /// weakening the key derivation; the upper bound keeps a hostile file
    /// from hanging the app.
    static let acceptedIterations = 100_000...10_000_000
    public static let minimumPassphraseLength = 10

    /// The app gives each case a message in the user's language.
    public enum Error: Swift.Error, Equatable {
        case tooLarge
        case notABackup
        /// Made by a newer AuthBar than this one.
        case unsupportedVersion(Int)
        case wrongPassphraseOrDamaged
        case invalidContents
        case passphraseTooShort
        case keyDerivationFailed
    }

    struct Envelope: Codable {
        var format: String
        var version: Int
        var kdf: String
        var iterations: Int
        var salt: Data
        var cipher: String
        var sealed: Data

        static let formatName = "authbar-backup"
        static let kdfName = "PBKDF2-HMAC-SHA256"
        static let cipherName = "AES-256-GCM"

        /// Everything except the ciphertext, authenticated by GCM.
        var associatedData: Data {
            Data("\(format)\n\(version)\n\(kdf)\n\(iterations)\n\(cipher)\n".utf8) + salt
        }
    }

    // MARK: - Writing

    /// Encrypts the entries into backup file contents. Does not wipe the entries' secrets.
    public static func encrypt(_ entries: [ExportEntry], passphrase: String,
                               iterations: Int = defaultIterations) throws -> Data {
        guard passphrase.count >= minimumPassphraseLength else { throw Error.passphraseTooShort }

        guard acceptedIterations.contains(iterations),
              entries.allSatisfy({ !$0.secret.isEmpty && $0.account.parameters.isValid })
        else { throw Error.invalidContents }
        var plaintext = ProtobufWriter()
        defer { plaintext.wipe() }
        let contentSize = entries.reduce(0) { $0 + $1.secret.count + $1.account.issuer.utf8.count
            + $1.account.name.utf8.count }
        guard contentSize <= maxFileSize else { throw Error.tooLarge }
        plaintext.reserve(contentSize + entries.count * 40)
        for entry in entries {
            var e = ProtobufWriter()
            defer { e.wipe() }
            e.reserve(entry.secret.count + entry.account.issuer.utf8.count + entry.account.name.utf8.count + 36)
            entry.secret.withUnsafeBytes { e.field(1, bytes: $0) }
            e.field(2, string: entry.account.issuer)
            e.field(3, string: entry.account.name)
            e.field(4, varint: algorithmCode(entry.account.parameters.algorithm))
            e.field(5, varint: UInt64(entry.account.parameters.digits))
            e.field(6, varint: UInt64(entry.account.parameters.period))
            e.field(7, varint: entry.account.isPinned ? 1 : 0)
            e.field(8, varint: UInt64(clamping: entry.account.sortIndex))
            plaintext.field(1, bytes: e.bytes)
        }

        let salt = randomBytes(16)
        var envelope = Envelope(format: Envelope.formatName, version: formatVersion, kdf: Envelope.kdfName,
                                iterations: iterations, salt: salt, cipher: Envelope.cipherName, sealed: Data())
        let key = try deriveKey(passphrase: passphrase, salt: salt, iterations: iterations)
        let box = try AES.GCM.seal(plaintext.bytes, using: key, authenticating: envelope.associatedData)
        guard let combined = box.combined else { throw Error.keyDerivationFailed }
        envelope.sealed = combined

        let encoder = JSONEncoder()
        // Keep the encoded length independent of random slashes in the ciphertext.
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(envelope)
        // Base64 and the JSON envelope count towards the same limit as the file picker.
        guard data.count <= maxFileSize else { throw Error.tooLarge }
        return data
    }

    // MARK: - Reading

    /// Cheap check before asking for a passphrase.
    public static func validateHeader(_ data: Data) throws {
        _ = try envelope(from: data)
    }

    /// Decrypts backup file contents into candidates in the original list order.
    public static func decrypt(_ data: Data, passphrase: String) throws -> (candidates: [ImportCandidate], issues: [ImportIssue]) {
        let envelope = try envelope(from: data)
        let key = try deriveKey(passphrase: passphrase, salt: envelope.salt, iterations: envelope.iterations)
        var plaintext: Data
        do {
            let box = try AES.GCM.SealedBox(combined: envelope.sealed)
            plaintext = try AES.GCM.open(box, using: key, authenticating: envelope.associatedData)
        } catch {
            throw Error.wrongPassphraseOrDamaged
        }
        var bytes = [UInt8](plaintext)
        plaintext.wipe()
        defer { bytes.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) } }

        do {
            return try decodeEntries(bytes[...])
        } catch {
            throw Error.invalidContents
        }
    }

    static func envelope(from data: Data) throws -> Envelope {
        guard data.count <= maxFileSize else { throw Error.tooLarge }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              envelope.format == Envelope.formatName
        else { throw Error.notABackup }
        guard envelope.version == formatVersion else { throw Error.unsupportedVersion(envelope.version) }
        guard envelope.kdf == Envelope.kdfName, envelope.cipher == Envelope.cipherName,
              acceptedIterations.contains(envelope.iterations), envelope.salt.count >= 16
        else { throw Error.invalidContents }
        return envelope
    }

    static func decodeEntries(_ bytes: ArraySlice<UInt8>) throws -> (candidates: [ImportCandidate], issues: [ImportIssue]) {
        var reader = ProtobufReader(bytes)
        var candidates: [ImportCandidate] = []
        var issues: [ImportIssue] = []
        while !reader.isAtEnd {
            let (field, value) = try reader.next()
            guard field == 1, case .bytes(let sub) = value else { continue }
            switch try decodeEntry(sub) {
            case .success(let c): candidates.append(c)
            case .failure(let issue): issues.append(issue)
            }
        }
        return (candidates, issues)
    }

    static func decodeEntry(_ bytes: ArraySlice<UInt8>) throws -> Result<ImportCandidate, ImportIssue> {
        var reader = ProtobufReader(bytes)
        var secret: SensitiveBytes?
        var issuer = "", name = ""
        var algorithm: UInt64 = 1, digits: UInt64 = 6, period: UInt64 = 30
        var pinned = false
        var homeOrder: UInt64?
        while !reader.isAtEnd {
            let (field, value) = try reader.next()
            switch (field, value) {
            case (1, .bytes(let b)): secret = SensitiveBytes(bytes: b)
            case (2, .bytes(let b)): issuer = String(decoding: b, as: UTF8.self)
            case (3, .bytes(let b)): name = String(decoding: b, as: UTF8.self)
            case (4, .varint(let v)): algorithm = v
            case (5, .varint(let v)): digits = v
            case (6, .varint(let v)): period = v
            case (7, .varint(let v)): pinned = v != 0
            case (8, .varint(let v)): homeOrder = v
            default: continue
            }
        }
        let label = ImportIssue.label(issuer: issuer, name: name)
        func issue(_ reason: ImportIssue.Reason) -> Result<ImportCandidate, ImportIssue> {
            secret?.wipe()
            return .failure(ImportIssue(label: label, reason: reason))
        }
        let parameters: OTPParameters
        switch algorithm {
        case 1: parameters = OTPParameters(algorithm: .sha1, digits: Int(clamping: digits), period: Int(clamping: period))
        case 2: parameters = OTPParameters(algorithm: .sha256, digits: Int(clamping: digits), period: Int(clamping: period))
        case 3: parameters = OTPParameters(algorithm: .sha512, digits: Int(clamping: digits), period: Int(clamping: period))
        default: return issue(.unknownAlgorithm)
        }
        guard parameters.isValid else { return issue(.unsupportedDigitsOrPeriod) }
        guard let secret, !secret.isEmpty else { return issue(.missingSecret) }
        var candidate = ImportCandidate(issuer: issuer, name: name, parameters: parameters, secret: secret,
                                        isPinned: pinned)
        candidate.homeOrder = homeOrder
        return .success(candidate)
    }

    // MARK: - Helpers

    static func algorithmCode(_ algorithm: OTPAlgorithm) -> UInt64 {
        switch algorithm {
        case .sha1: 1
        case .sha256: 2
        case .sha512: 3
        }
    }

    static func randomBytes(_ count: Int) -> Data {
        var data = Data(count: count)
        let status = data.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, count, $0.baseAddress!) }
        precondition(status == errSecSuccess, "SecRandomCopyBytes failed")
        return data
    }

    static func deriveKey(passphrase: String, salt: Data, iterations: Int) throws -> SymmetricKey {
        var password = Data(passphrase.precomposedStringWithCanonicalMapping.utf8)
        defer { password.wipe() }
        var derived = [UInt8](repeating: 0, count: 32)
        defer { derived.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) } }
        let status = password.withUnsafeBytes { pw in
            salt.withUnsafeBytes { s in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),
                                     pw.baseAddress?.assumingMemoryBound(to: CChar.self), pw.count,
                                     s.baseAddress?.assumingMemoryBound(to: UInt8.self), s.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations),
                                     &derived, derived.count)
            }
        }
        guard status == kCCSuccess else { throw Error.keyDerivationFailed }
        return SymmetricKey(data: derived)
    }
}
