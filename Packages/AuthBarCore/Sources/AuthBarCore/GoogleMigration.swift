import Foundation

/// One QR code from a Google Authenticator "Transfer accounts" export
/// (`otpauth-migration://offline?data=<base64 protobuf>`).
public struct MigrationBatch: Sendable {
    public var batchID: Int32
    public var batchIndex: Int
    public var batchSize: Int
    public var candidates: [ImportCandidate]
    public var issues: [ImportIssue]
}

public enum GoogleMigration {
    public enum Error: Swift.Error, LocalizedError, Equatable {
        case notMigrationURI
        case invalidPayload

        public var errorDescription: String? {
            switch self {
            case .notMigrationURI: "This QR code is not a Google Authenticator export."
            case .invalidPayload: "The export QR code could not be read. Try scanning it again."
            }
        }
    }

    public static func isMigrationURI(_ string: String) -> Bool {
        string.lowercased().hasPrefix("otpauth-migration://")
    }

    public static func parse(_ string: String) throws -> MigrationBatch {
        guard isMigrationURI(string),
              let components = URLComponents(string: string),
              var encoded = components.queryItems?.first(where: { $0.name == "data" })?.value
        else { throw Error.notMigrationURI }

        // Some scanners turn "+" into spaces; base64 padding may be missing.
        encoded = encoded.replacingOccurrences(of: " ", with: "+")
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while encoded.count % 4 != 0 { encoded.append("=") }
        guard var data = Data(base64Encoded: encoded) else { throw Error.invalidPayload }
        var bytes = [UInt8](data)
        data.wipe()
        defer { bytes.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) } }

        do {
            return try decodePayload(bytes[...])
        } catch {
            throw Error.invalidPayload
        }
    }

    // MigrationPayload { repeated OtpParameters otp_parameters = 1; int32 version = 2;
    //   int32 batch_size = 3; int32 batch_index = 4; int32 batch_id = 5; }
    static func decodePayload(_ bytes: ArraySlice<UInt8>) throws -> MigrationBatch {
        var reader = ProtobufReader(bytes)
        var batch = MigrationBatch(batchID: 0, batchIndex: 0, batchSize: 1, candidates: [], issues: [])
        while !reader.isAtEnd {
            let (field, value) = try reader.next()
            switch (field, value) {
            case (1, .bytes(let sub)):
                switch try decodeOTP(sub) {
                case .success(let c): batch.candidates.append(c)
                case .failure(let issue): batch.issues.append(issue)
                }
            case (3, .varint(let v)): batch.batchSize = max(1, Int(truncatingIfNeeded: Int32(truncatingIfNeeded: v)))
            case (4, .varint(let v)): batch.batchIndex = max(0, Int(truncatingIfNeeded: Int32(truncatingIfNeeded: v)))
            case (5, .varint(let v)): batch.batchID = Int32(truncatingIfNeeded: v)
            default: continue
            }
        }
        guard batch.batchIndex < batch.batchSize else { throw Error.invalidPayload }
        return batch
    }

    // OtpParameters { bytes secret = 1; string name = 2; string issuer = 3;
    //   Algorithm algorithm = 4; DigitCount digits = 5; OtpType type = 6; int64 counter = 7; }
    static func decodeOTP(_ bytes: ArraySlice<UInt8>) throws -> Result<ImportCandidate, ImportIssue> {
        var reader = ProtobufReader(bytes)
        var secret: SensitiveBytes?
        var name = ""
        var issuer = ""
        var algorithm: UInt64 = 0
        var digits: UInt64 = 0
        var type: UInt64 = 0

        while !reader.isAtEnd {
            let (field, value) = try reader.next()
            switch (field, value) {
            case (1, .bytes(let b)): secret = SensitiveBytes(bytes: b)
            case (2, .bytes(let b)): name = String(decoding: b, as: UTF8.self)
            case (3, .bytes(let b)): issuer = String(decoding: b, as: UTF8.self)
            case (4, .varint(let v)): algorithm = v
            case (5, .varint(let v)): digits = v
            case (6, .varint(let v)): type = v
            default: continue
            }
        }

        // Google stores the label as "Issuer:account" in `name` for many entries.
        let split = OTPAuthURI.splitLabel(name)
        if !split.issuer.isEmpty, issuer.isEmpty || split.issuer.caseInsensitiveCompare(issuer) == .orderedSame {
            if issuer.isEmpty { issuer = split.issuer }
            name = split.name
        }
        let label = issuer.isEmpty ? name : "\(issuer) (\(name))"
        func issue(_ reason: String) -> Result<ImportCandidate, ImportIssue> {
            secret?.wipe()
            return .failure(ImportIssue(label: label.isEmpty ? "Unnamed account" : label, reason: reason))
        }

        switch type {
        case 1: return issue("Counter-based (HOTP) accounts are not supported.")
        case 0, 2: break
        default: return issue("Unknown OTP type.")
        }

        var parameters = OTPParameters.standard
        switch algorithm {
        case 0, 1: parameters.algorithm = .sha1
        case 2: parameters.algorithm = .sha256
        case 3: parameters.algorithm = .sha512
        case 4: return issue("MD5-based codes are not supported.")
        default: return issue("Unknown algorithm.")
        }
        switch digits {
        case 0, 1: parameters.digits = 6
        case 2: parameters.digits = 8
        default: return issue("Unsupported number of digits.")
        }

        guard let secret, !secret.isEmpty else { return issue("The account has no secret key.") }
        return .success(ImportCandidate(issuer: issuer, name: name, parameters: parameters, secret: secret))
    }
}

/// Collects the QR codes of a multi-part export scanned one after another.
public struct MigrationSession: Sendable {
    public enum AddResult: Equatable, Sendable {
        case added
        case alreadyScanned
        case differentExport
    }

    public private(set) var batchID: Int32?
    public private(set) var batchSize = 0
    public private(set) var scannedIndices: Set<Int> = []
    public private(set) var candidates: [ImportCandidate] = []
    public private(set) var issues: [ImportIssue] = []

    public init() {}

    public var scannedCount: Int { scannedIndices.count }
    public var isComplete: Bool { batchSize > 0 && scannedIndices.count == batchSize }
    public var hasStarted: Bool { batchID != nil }

    /// e.g. "2 of 3"
    public var progressText: String { "\(scannedCount) of \(batchSize)" }

    public mutating func add(_ batch: MigrationBatch) -> AddResult {
        if let batchID {
            guard batchID == batch.batchID, batchSize == batch.batchSize else { return .differentExport }
        } else {
            batchID = batch.batchID
            batchSize = batch.batchSize
        }
        guard !scannedIndices.contains(batch.batchIndex) else { return .alreadyScanned }
        scannedIndices.insert(batch.batchIndex)
        for c in batch.candidates where !candidates.contains(where: { $0.isDuplicate(of: c) }) {
            candidates.append(c)
        }
        issues.append(contentsOf: batch.issues)
        return .added
    }
}
