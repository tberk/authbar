import Foundation
import Testing
@testable import AuthBarCore

private func entry(_ issuer: String, _ name: String, secret: [UInt8] = Array("12345678901234567890".utf8),
                   parameters: OTPParameters = .standard, pinned: Bool = false, index: Int = 0) -> ExportEntry {
    ExportEntry(account: Account(issuer: issuer, name: name, parameters: parameters, isPinned: pinned, sortIndex: index),
                secret: SensitiveBytes(bytes: secret))
}

private let passphrase = "correct horse battery"
private let fastIterations = 100_000

struct BackupTests {
    @Test func roundTripsAllFieldsInOrder() throws {
        let entries = [
            entry("GitHub", "me@example.com", pinned: true, index: 0),
            entry("", "plain", secret: [1, 2, 3, 4, 5], parameters: OTPParameters(algorithm: .sha512, digits: 8, period: 60), index: 1),
            entry("Bänk ✓", "名前", secret: Array(repeating: 0xAB, count: 64), index: 2),
        ]
        let file = try Backup.encrypt(entries, passphrase: passphrase, iterations: fastIterations)
        try Backup.validateHeader(file)
        let (candidates, issues) = try Backup.decrypt(file, passphrase: passphrase)

        #expect(issues.isEmpty)
        #expect(candidates.count == 3)
        for (c, e) in zip(candidates, entries) {
            #expect(c.issuer == e.account.issuer)
            #expect(c.name == e.account.name)
            #expect(c.parameters == e.account.parameters)
            #expect(c.isPinned == e.account.isPinned)
            #expect(c.secret.isEqual(to: e.secret))
        }
    }

    @Test func fileContainsNoPlaintext() throws {
        let file = try Backup.encrypt([entry("VerySecretIssuer", "someone")], passphrase: passphrase, iterations: fastIterations)
        let text = String(decoding: file, as: UTF8.self)
        #expect(!text.contains("VerySecretIssuer"))
        #expect(!text.contains("someone"))
        #expect(text.contains("authbar-backup"))
    }

    @Test func wrongPassphraseFails() throws {
        let file = try Backup.encrypt([entry("A", "b")], passphrase: passphrase, iterations: fastIterations)
        #expect(throws: Backup.Error.wrongPassphraseOrDamaged) {
            try Backup.decrypt(file, passphrase: "incorrect horse battery")
        }
    }

    @Test func tamperedHeaderFails() throws {
        let file = try Backup.encrypt([entry("A", "b")], passphrase: passphrase, iterations: fastIterations)
        var json = try JSONSerialization.jsonObject(with: file) as! [String: Any]
        json["iterations"] = fastIterations + 1
        let tampered = try JSONSerialization.data(withJSONObject: json)
        #expect(throws: Backup.Error.wrongPassphraseOrDamaged) {
            try Backup.decrypt(tampered, passphrase: passphrase)
        }
    }

    @Test func rejectsWeakIterationsAndOtherFiles() throws {
        #expect(throws: Backup.Error.notABackup) { try Backup.validateHeader(Data("hello".utf8)) }
        let file = try Backup.encrypt([entry("A", "b")], passphrase: passphrase, iterations: fastIterations)
        var json = try JSONSerialization.jsonObject(with: file) as! [String: Any]
        json["iterations"] = 1
        #expect(throws: Backup.Error.invalidContents) {
            try Backup.validateHeader(try JSONSerialization.data(withJSONObject: json))
        }
        json["iterations"] = fastIterations
        json["version"] = 2
        #expect(throws: Backup.Error.unsupportedVersion(2)) {
            try Backup.validateHeader(try JSONSerialization.data(withJSONObject: json))
        }
    }

    @Test func requiresPassphraseLength() {
        #expect(throws: Backup.Error.passphraseTooShort) {
            try Backup.encrypt([entry("A", "b")], passphrase: "short", iterations: fastIterations)
        }
    }

    @Test func eachExportUsesFreshSalt() throws {
        let a = try Backup.encrypt([entry("A", "b")], passphrase: passphrase, iterations: fastIterations)
        let b = try Backup.encrypt([entry("A", "b")], passphrase: passphrase, iterations: fastIterations)
        #expect(a != b)
    }
}

struct GoogleExportTests {
    @Test func roundTripsThroughParser() throws {
        let entries = [
            entry("GitHub", "me@example.com"),
            entry("AWS", "root", parameters: OTPParameters(algorithm: .sha256, digits: 8, period: 30)),
        ]
        let export = try GoogleMigration.export(entries, batchID: 7)
        #expect(export.skipped.isEmpty)
        #expect(export.codes.count == 1)

        let batch = try GoogleMigration.parse(String(decoding: export.codes[0], as: UTF8.self))
        #expect(batch.batchID == 7)
        #expect(batch.batchSize == 1)
        #expect(batch.candidates.count == 2)
        for (c, e) in zip(batch.candidates, entries) {
            #expect(c.issuer == e.account.issuer)
            #expect(c.name == e.account.name)
            #expect(c.parameters == e.account.parameters)
            #expect(c.secret.isEqual(to: e.secret))
        }
    }

    @Test func skipsNonStandardPeriods() throws {
        let export = try GoogleMigration.export([entry("A", "a"), entry("B", "b", parameters: OTPParameters(period: 60))])
        #expect(export.skipped.map(\.label) == ["B (b)"])
        #expect(export.skipped.map(\.reason) == [.periodNotExportable(seconds: 60)])
    }

    @Test func splitsIntoBatchesThatReassemble() throws {
        let entries = (0..<23).map { entry("Issuer \($0)", "user\($0)@example.com") }
        let export = try GoogleMigration.export(entries)
        #expect(export.codes.count == 3)

        var session = MigrationSession()
        for code in export.codes.reversed() {
            #expect(session.add(try GoogleMigration.parse(String(decoding: code, as: UTF8.self))) == .added)
        }
        #expect(session.isComplete)
        #expect(Set(session.candidates.map(\.issuer)) == Set(entries.map(\.account.issuer)))
    }
}

extension BackupTests {
    @Test func enforcesSizeOnReadAndWrite() throws {
        let over = Data(repeating: 0, count: Backup.maxFileSize + 1)
        #expect(throws: Backup.Error.tooLarge) { try Backup.validateHeader(over) }
        #expect(throws: Backup.Error.tooLarge) { try Backup.decrypt(over, passphrase: passphrase) }
        #expect(throws: Backup.Error.notABackup) { try Backup.validateHeader(over.dropLast()) }
        // Check both the raw input bound and the final JSON/base64 expansion.
        for size in [Backup.maxFileSize + 1, Backup.maxFileSize * 3 / 4] {
            let item = entry("Example", String(repeating: "a", count: size))
            #expect(throws: Backup.Error.tooLarge) {
                try Backup.encrypt([item], passphrase: passphrase, iterations: fastIterations)
            }
        }
    }

    @Test func neverWritesAnEntryThatRestoreWouldSkip() {
        let invalid = [entry("A", "user", secret: []), entry("B", "user", parameters: .init(digits: 7)),
                       entry("C", "user", parameters: .init(period: -1))]
        for item in invalid {
            #expect(throws: Backup.Error.invalidContents) {
                try Backup.encrypt([entry("Valid", ""), item], passphrase: passphrase, iterations: fastIterations)
            }
        }
    }

    @Test func rejectsUnimportableIterationCountsOnWrite() {
        for iterations in [-1, 99_999, 10_000_001, Int.max] {
            #expect(throws: Backup.Error.invalidContents) {
                try Backup.encrypt([], passphrase: passphrase, iterations: iterations)
            }
        }
    }

    @Test func preservesPinnedAndHomeOrderIndependently() throws {
        let entries = [entry("D", "", pinned: true, index: 9), entry("B", "", pinned: true, index: 4),
                       entry("A", "", index: 2), entry("C", "", index: 7)]
        let file = try Backup.encrypt(entries, passphrase: passphrase, iterations: fastIterations)
        let candidates = try Backup.decrypt(file, passphrase: passphrase).candidates
        let existing = Account(issuer: "Existing", name: "", isPinned: true, sortIndex: 5, pinIndex: 10)
        let restored = AccountList.imported(candidates, after: [existing])
        #expect(AccountList.sorted([existing] + restored).map(\.issuer) == ["Existing", "D", "B", "A", "C"])
        let unpinned = restored.map { $0.isPinned ? AccountList.togglingPin($0, in: restored) : $0 }
        #expect(AccountList.sorted(unpinned).map(\.issuer) == ["A", "B", "C", "D"])
        #expect(unpinned.map(\.sortIndex).sorted() == [6, 7, 8, 9])
    }

    @Test func oldBackupsUseFileOrderAndUntrustedRanksAreRebased() throws {
        var old = ProtobufWriter()
        old.field(1, bytes: [1, 2, 3])
        old.field(7, varint: 1)
        let first = try Backup.decodeEntry(old.bytes[...]).get()
        #expect(first.homeOrder == nil)
        #expect(first.isPinned)
        let second = try Backup.decodeEntry(old.bytes[...]).get()
        #expect(AccountList.imported([first, second], after: []).map(\.sortIndex) == [0, 1])
        old.field(8, varint: UInt64.max)
        let last = try Backup.decodeEntry(old.bytes[...]).get()
        #expect(AccountList.imported([last, first], after: []).map(\.sortIndex) == [1, 0])
    }
}

extension GoogleExportTests {
    @Test func rejectsMorePagesThanCanBeImported() throws {
        let pages = GoogleMigration.maxBatchSize
        let count = pages * GoogleMigration.maxEntriesPerCode
        let entries = (0..<count).map { entry("Service", "user\($0)") }
        let export = try GoogleMigration.export(entries)
        #expect(export.codes.count == pages)
        #expect(try GoogleMigration.parse(String(decoding: export.codes.last!, as: UTF8.self)).batchSize == pages)
        #expect(throws: GoogleMigration.Error.transferTooLarge) {
            try GoogleMigration.export(entries + [entry("Extra", "")])
        }
    }

    @Test func reportsUnrenderableEntryAndKeepsOtherAccounts() throws {
        let export = try GoogleMigration.export([entry("A", "user"), entry("B", String(repeating: "名", count: 800))])
        #expect(export.skipped.map(\.reason) == [.tooLargeForQR])
        #expect(export.codes.count == 1)
        let batch = try GoogleMigration.parse(String(decoding: export.codes[0], as: UTF8.self))
        #expect(batch.candidates.map(\.issuer) == ["A"])
    }

    @Test func limitsPercentEncodedSizeToo() {
        let large = entry("Example", "user", secret: Array(repeating: 255, count: 800))
        #expect(throws: GoogleMigration.Error.transferTooLarge) { try GoogleMigration.export([large]) }
    }

    @Test func codeSettingsArePartOfDuplicateIdentity() throws {
        let entries = [entry("A", "user"), entry("a", "USER", parameters: .init(digits: 8)),
                       entry("A", "user", parameters: .init(algorithm: .sha512)), entry("a", "user")]
        let export = try GoogleMigration.export(entries)
        var session = MigrationSession()
        let batch = try GoogleMigration.parse(String(decoding: export.codes[0], as: UTF8.self))
        #expect(session.add(batch) == .added)
        #expect(session.candidates.map(\.parameters) == entries.prefix(3).map(\.account.parameters))
        let candidate = try #require(session.candidates.first)
        #expect(!candidate.matches(issuer: "A", name: "user", parameters: .init(period: 60)))
        #expect(candidate.matches(issuer: "a", name: "USER", parameters: .standard))
    }
}
