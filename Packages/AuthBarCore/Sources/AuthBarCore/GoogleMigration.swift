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
    /// The app gives each case a message in the user's language.
    public enum Error: Swift.Error, Equatable {
        case notMigrationURI
        case invalidPayload
        case transferTooLarge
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

    /// Most QR codes one export may claim to span. Google Authenticator puts
    /// about ten accounts in each, so this is far above any real export; it
    /// keeps a crafted code from making the scan progress row unbounded.
    static let maxBatchSize = 100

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
        guard batch.batchIndex < batch.batchSize, batch.batchSize <= maxBatchSize else { throw Error.invalidPayload }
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
        let label = ImportIssue.label(issuer: issuer, name: name)
        func issue(_ reason: ImportIssue.Reason) -> Result<ImportCandidate, ImportIssue> {
            secret?.wipe()
            return .failure(ImportIssue(label: label, reason: reason))
        }

        switch type {
        case 1: return issue(.counterBased)
        case 0, 2: break
        default: return issue(.unknownType)
        }

        var parameters = OTPParameters.standard
        switch algorithm {
        case 0, 1: parameters.algorithm = .sha1
        case 2: parameters.algorithm = .sha256
        case 3: parameters.algorithm = .sha512
        case 4: return issue(.md5Algorithm)
        default: return issue(.unknownAlgorithm)
        }
        switch digits {
        case 0, 1: parameters.digits = 6
        case 2: parameters.digits = 8
        default: return issue(.unsupportedDigits)
        }

        guard let secret, !secret.isEmpty else { return issue(.missingSecret) }
        return .success(ImportCandidate(issuer: issuer, name: name, parameters: parameters, secret: secret))
    }
}

// MARK: - Exporting

extension GoogleMigration {
    /// Most accounts per QR code. Google Authenticator itself uses 10, and phone
    /// cameras read codes of this size reliably.
    static let maxEntriesPerCode = 10
    /// Rough payload cap per code (before base64), so long names still fit a readable QR code.
    static let maxPayloadBytes = 900
    /// Percent-encoding can expand a small binary payload substantially.
    static let maxURIBytes = 1800

    public struct Export: Sendable {
        /// ASCII `otpauth-migration://` URIs, one per QR code. They contain
        /// secrets: render them and wipe them; never turn them into `String`s.
        public var codes: [Data]
        /// Accounts that the Google format can't describe.
        public var skipped: [ImportIssue]

        public mutating func wipe() {
            for index in codes.indices { codes[index].wipe() }
            codes.removeAll()
        }
    }

    /// Encodes accounts as a Google Authenticator "Transfer accounts" export.
    /// Does not wipe the entries' secrets.
    public static func export(_ entries: [ExportEntry], batchID: Int32 = .random(in: 1...Int32.max)) throws -> Export {
        var skipped: [ImportIssue] = []
        var encoded: [ProtobufWriter] = []
        defer { for i in encoded.indices { encoded[i].wipe() } }

        for entry in entries {
            let account = entry.account
            guard account.parameters.period == 30 else {
                skipped.append(ImportIssue(label: ImportIssue.label(issuer: account.issuer, name: account.name),
                                           reason: .periodNotExportable(seconds: account.parameters.period)))
                continue
            }
            var otp = ProtobufWriter()
            otp.reserve(entry.secret.count + account.issuer.utf8.count + account.name.utf8.count + 24)
            entry.secret.withUnsafeBytes { otp.field(1, bytes: $0) }
            otp.field(2, string: account.name)
            otp.field(3, string: account.issuer)
            otp.field(4, varint: Backup.algorithmCode(account.parameters.algorithm))
            otp.field(5, varint: account.parameters.digits == 8 ? 2 : 1)
            otp.field(6, varint: 2) // TOTP
            guard otp.bytes.count + 4 <= maxPayloadBytes else {
                otp.wipe()
                skipped.append(ImportIssue(label: ImportIssue.label(issuer: account.issuer, name: account.name),
                                           reason: .tooLargeForQR))
                continue
            }
            encoded.append(otp)
        }

        // Group into batches by count and size.
        var batches: [[Int]] = []
        var current: [Int] = []
        var currentSize = 0
        for (i, otp) in encoded.enumerated() {
            let size = otp.bytes.count + 4
            if !current.isEmpty, current.count == maxEntriesPerCode || currentSize + size > maxPayloadBytes {
                batches.append(current)
                current = []
                currentSize = 0
            }
            current.append(i)
            currentSize += size
        }
        if !current.isEmpty { batches.append(current) }

        guard batches.count <= maxBatchSize else { throw Error.transferTooLarge }
        var codes: [Data] = []
        for (index, batch) in batches.enumerated() {
            var payload = ProtobufWriter()
            defer { payload.wipe() }
            payload.reserve(batch.reduce(0) { $0 + encoded[$1].bytes.count + 4 } + 32)
            for i in batch { payload.field(1, bytes: encoded[i].bytes) }
            payload.field(2, varint: 1) // version
            payload.field(3, varint: UInt64(batches.count))
            payload.field(4, varint: UInt64(index))
            payload.field(5, varint: UInt64(UInt32(bitPattern: batchID)))
            codes.append(uri(for: payload.bytes))
            guard codes[index].count <= maxURIBytes else {
                for i in codes.indices { codes[i].wipe() }
                throw Error.transferTooLarge
            }
        }
        return Export(codes: codes, skipped: skipped)
    }

    /// `otpauth-migration://offline?data=` + percent-encoded base64, built byte by byte.
    static func uri(for payload: [UInt8]) -> Data {
        var raw = Data(payload)
        var base64 = raw.base64EncodedData()
        raw.wipe()
        defer { base64.wipe() }
        var out = Data()
        out.reserveCapacity(40 + base64.count * 3 / 2)
        out.append(contentsOf: Array("otpauth-migration://offline?data=".utf8))
        let hex = Array("0123456789ABCDEF".utf8)
        for b in base64 {
            switch b {
            case UInt8(ascii: "+"), UInt8(ascii: "/"), UInt8(ascii: "="):
                out.append(UInt8(ascii: "%"))
                out.append(hex[Int(b >> 4)])
                out.append(hex[Int(b & 0xF)])
            default:
                out.append(b)
            }
        }
        return out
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
    private var index = ImportIndex()
    public private(set) var scannedIndices: Set<Int> = []
    public private(set) var candidates: [ImportCandidate] = []
    public private(set) var issues: [ImportIssue] = []

    public init() {}

    public var scannedCount: Int { scannedIndices.count }
    public var isComplete: Bool { batchSize > 0 && scannedIndices.count == batchSize }
    public var hasStarted: Bool { batchID != nil }

    public mutating func add(_ batch: MigrationBatch) -> AddResult {
        if let batchID {
            guard batchID == batch.batchID, batchSize == batch.batchSize else { return .differentExport }
        } else {
            batchID = batch.batchID
            batchSize = batch.batchSize
        }
        guard !scannedIndices.contains(batch.batchIndex) else { return .alreadyScanned }
        scannedIndices.insert(batch.batchIndex)
        for c in batch.candidates where index.insert(c) {
            candidates.append(c)
        }
        issues.append(contentsOf: batch.issues)
        return .added
    }
}
