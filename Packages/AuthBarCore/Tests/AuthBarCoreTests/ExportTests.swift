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
        let export = GoogleMigration.export(entries, batchID: 7)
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

    @Test func skipsNonStandardPeriods() {
        let export = GoogleMigration.export([entry("A", "a"), entry("B", "b", parameters: OTPParameters(period: 60))])
        #expect(export.skipped.map(\.label) == ["B (b)"])
        #expect(export.skipped.map(\.reason) == [.periodNotExportable(seconds: 60)])
    }

    @Test func splitsIntoBatchesThatReassemble() throws {
        let entries = (0..<23).map { entry("Issuer \($0)", "user\($0)@example.com") }
        let export = GoogleMigration.export(entries)
        #expect(export.codes.count == 3)

        var session = MigrationSession()
        for code in export.codes.reversed() {
            #expect(session.add(try GoogleMigration.parse(String(decoding: code, as: UTF8.self))) == .added)
        }
        #expect(session.isComplete)
        #expect(Set(session.candidates.map(\.issuer)) == Set(entries.map(\.account.issuer)))
    }
}
