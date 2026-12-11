import Foundation
import Testing
@testable import AuthBarCore

/// Tiny protobuf encoder used to build Google migration payloads for tests.
private struct PB {
    var bytes: [UInt8] = []
    mutating func varint(_ v: UInt64) {
        var v = v
        while v >= 0x80 { bytes.append(UInt8(v & 0x7F) | 0x80); v >>= 7 }
        bytes.append(UInt8(v))
    }
    mutating func field(_ n: UInt64, _ v: UInt64) { varint(n << 3); varint(v) }
    mutating func field(_ n: UInt64, _ b: [UInt8]) { varint(n << 3 | 2); varint(UInt64(b.count)); bytes += b }
    mutating func field(_ n: UInt64, _ s: String) { field(n, Array(s.utf8)) }
}

private func otp(secret: [UInt8], name: String, issuer: String, algorithm: UInt64 = 1, digits: UInt64 = 1, type: UInt64 = 2) -> [UInt8] {
    var p = PB()
    p.field(1, secret); p.field(2, name); p.field(3, issuer)
    p.field(4, algorithm); p.field(5, digits); p.field(6, type)
    return p.bytes
}

private func migrationURI(_ otps: [[UInt8]], index: UInt64 = 0, size: UInt64 = 1, id: UInt64 = 42) -> String {
    var p = PB()
    for o in otps { p.field(1, o) }
    p.field(2, 1); p.field(3, size); p.field(4, index); p.field(5, id)
    let b64 = Data(p.bytes).base64EncodedString()
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-._~")
    return "otpauth-migration://offline?data=" + b64.addingPercentEncoding(withAllowedCharacters: allowed)!
}

private let key = Array("12345678901234567890".utf8)

struct OTPAuthURITests {
    @Test func parsesFullURI() throws {
        let uri = "otpauth://totp/ACME%20Co:john@example.com?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=ACME%20Co&algorithm=SHA256&digits=8&period=60"
        let c = try OTPAuthURI.parse(uri)
        #expect(c.issuer == "ACME Co")
        #expect(c.name == "john@example.com")
        #expect(c.parameters == OTPParameters(algorithm: .sha256, digits: 8, period: 60))
        c.secret.withUnsafeBytes { #expect(Array($0) == key) }
    }

    @Test func defaultsAndLabelIssuer() throws {
        let c = try OTPAuthURI.parse("otpauth://totp/GitHub:me?secret=GEZDGNBV")
        #expect(c.issuer == "GitHub")
        #expect(c.name == "me")
        #expect(c.parameters == .standard)
    }

    @Test func rejectsHOTPAndBadInput() {
        #expect(throws: OTPAuthURI.Error.unsupportedType("hotp")) { try OTPAuthURI.parse("otpauth://hotp/x?secret=GEZDGNBV&counter=1") }
        #expect(throws: OTPAuthURI.Error.missingSecret) { try OTPAuthURI.parse("otpauth://totp/x") }
        #expect(throws: OTPAuthURI.Error.invalidSecret) { try OTPAuthURI.parse("otpauth://totp/x?secret=1111") }
        #expect(throws: OTPAuthURI.Error.invalidDigits) { try OTPAuthURI.parse("otpauth://totp/x?secret=GEZDGNBV&digits=7") }
        #expect(throws: OTPAuthURI.Error.notOTPAuth) { try OTPAuthURI.parse("https://example.com") }
    }
}

struct GoogleMigrationTests {
    @Test func parsesAccountsAndReportsUnsupported() throws {
        let uri = migrationURI([
            otp(secret: key, name: "alice@example.com", issuer: "Example"),
            otp(secret: key, name: "Google:bob@gmail.com", issuer: "", algorithm: 3, digits: 2),
            otp(secret: key, name: "counter", issuer: "Bank", type: 1),
            otp(secret: key, name: "old", issuer: "Legacy", algorithm: 4),
        ])
        let batch = try GoogleMigration.parse(uri)
        #expect(batch.batchID == 42)
        #expect(batch.candidates.count == 2)
        #expect(batch.candidates[0].issuer == "Example")
        #expect(batch.candidates[1].issuer == "Google")
        #expect(batch.candidates[1].name == "bob@gmail.com")
        #expect(batch.candidates[1].parameters == OTPParameters(algorithm: .sha512, digits: 8, period: 30))
        #expect(batch.issues.count == 2)
        #expect(batch.issues[0].reason == .counterBased)
        #expect(batch.issues[0].label == "Bank (counter)")
        #expect(batch.issues[1].reason == .md5Algorithm)
        #expect(batch.issues[1].label == "Legacy (old)")
    }

    /// One entry that can't be imported, and why.
    private func rejection(_ entry: [UInt8]) throws -> ImportIssue {
        let batch = try GoogleMigration.parse(migrationURI([entry]))
        #expect(batch.candidates.isEmpty)
        return try #require(batch.issues.first)
    }

    @Test func reportsWhyAnEntryIsRejected() throws {
        #expect(try rejection(otp(secret: key, name: "a", issuer: "A", type: 9)).reason == .unknownType)
        #expect(try rejection(otp(secret: key, name: "a", issuer: "A", algorithm: 9)).reason == .unknownAlgorithm)
        #expect(try rejection(otp(secret: key, name: "a", issuer: "A", digits: 9)).reason == .unsupportedDigits)
        #expect(try rejection(otp(secret: [], name: "a", issuer: "A")).reason == .missingSecret)
    }

    @Test func labelsAnEntryByWhatItHas() throws {
        #expect(try rejection(otp(secret: [], name: "a", issuer: "A")).label == "A (a)")
        #expect(try rejection(otp(secret: [], name: "", issuer: "A")).label == "A")
        #expect(try rejection(otp(secret: [], name: "a", issuer: "")).label == "a")
        // The app names an entry that has neither.
        #expect(try rejection(otp(secret: [], name: "", issuer: "")).label == "")
    }

    @Test func importedSecretGeneratesRFCCode() throws {
        let batch = try GoogleMigration.parse(migrationURI([otp(secret: key, name: "a", issuer: "b", digits: 2)]))
        let code = TOTP.code(secret: batch.candidates[0].secret, at: Date(timeIntervalSince1970: 59), parameters: batch.candidates[0].parameters)
        #expect(code == "94287082")
    }

    @Test func rejectsGarbage() {
        #expect(throws: GoogleMigration.Error.invalidPayload) { try GoogleMigration.parse("otpauth-migration://offline?data=%2F%2F%2F%2F") }
        #expect(throws: GoogleMigration.Error.notMigrationURI) { try GoogleMigration.parse("otpauth://totp/x?secret=A") }
    }

    @Test func rejectsOversizedBatchCount() throws {
        let entry = otp(secret: key, name: "a", issuer: "b")
        #expect(try GoogleMigration.parse(migrationURI([entry], size: 100)).batchSize == 100)
        #expect(throws: GoogleMigration.Error.invalidPayload) { try GoogleMigration.parse(migrationURI([entry], size: 101)) }
        #expect(throws: GoogleMigration.Error.invalidPayload) {
            try GoogleMigration.parse(migrationURI([entry], size: UInt64(Int32.max)))
        }
    }

    @Test func multiPartSession() throws {
        var session = MigrationSession()
        let a = try GoogleMigration.parse(migrationURI([otp(secret: key, name: "a", issuer: "A")], index: 0, size: 3))
        let b = try GoogleMigration.parse(migrationURI([otp(secret: key, name: "b", issuer: "B")], index: 1, size: 3))
        let other = try GoogleMigration.parse(migrationURI([], index: 2, size: 3, id: 7))
        let dup = try GoogleMigration.parse(migrationURI([otp(secret: key, name: "a", issuer: "a")], index: 2, size: 3))

        #expect(session.add(a) == .added)
        #expect(session.scannedCount == 1)
        #expect(session.batchSize == 3)
        #expect(session.add(a) == .alreadyScanned)
        #expect(session.add(other) == .differentExport)
        #expect(session.add(b) == .added)
        #expect(!session.isComplete)
        #expect(session.add(dup) == .added)
        #expect(session.isComplete)
        #expect(session.scannedCount == 3)
        #expect(session.candidates.count == 2) // duplicate "a" skipped
    }
}

struct AccountListTests {
    let accounts = [
        Account(issuer: "GitHub", name: "me", sortIndex: 0),
        Account(issuer: "Google", name: "work@corp.com", isPinned: true, sortIndex: 1),
        Account(issuer: "Café", name: "x", sortIndex: 2),
        Account(issuer: "AWS", name: "root", sortIndex: 3),
    ]

    @Test func pinnedFirst() {
        #expect(AccountList.sorted(accounts).map(\.issuer) == ["Google", "GitHub", "Café", "AWS"])
    }

    @Test func search() {
        #expect(AccountList.filter(accounts, query: "cafe").map(\.issuer) == ["Café"])
        #expect(AccountList.filter(accounts, query: "CORP").map(\.issuer) == ["Google"])
        #expect(AccountList.filter(accounts, query: " ").count == 4)
    }

    @Test func moveWithinSection() {
        let changed = AccountList.move(in: accounts, pinned: false, from: [2], to: 0)
        var merged = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        for c in changed { merged[c.id] = c }
        #expect(AccountList.sorted(Array(merged.values)).map(\.issuer) == ["Google", "AWS", "GitHub", "Café"])
    }

    /// The order after dropping the account `moving` on the account `target`.
    private func order(dropping moving: String, on target: String) -> [String] {
        let id = { issuer in accounts.first { $0.issuer == issuer }!.id }
        var merged = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        for c in AccountList.move(in: accounts, id: id(moving), onto: id(target)) { merged[c.id] = c }
        return AccountList.sorted(Array(merged.values)).map(\.issuer)
    }

    @Test func dropOnEarlierAccountTakesItsPlace() {
        #expect(order(dropping: "AWS", on: "GitHub") == ["Google", "AWS", "GitHub", "Café"])
    }

    @Test func dropOnLaterAccountTakesItsPlace() {
        #expect(order(dropping: "GitHub", on: "AWS") == ["Google", "Café", "AWS", "GitHub"])
        #expect(order(dropping: "GitHub", on: "Café") == ["Google", "Café", "GitHub", "AWS"])
    }

    @Test func dropThatCannotMoveChangesNothing() {
        let github = accounts[0].id, google = accounts[1].id
        #expect(AccountList.move(in: accounts, id: github, onto: github).isEmpty)
        // Pinned and unpinned accounts are separate sections.
        #expect(AccountList.move(in: accounts, id: github, onto: google).isEmpty)
        #expect(AccountList.move(in: accounts, id: google, onto: github).isEmpty)
        #expect(AccountList.move(in: accounts, id: UUID(), onto: github).isEmpty)
        #expect(AccountList.move(in: accounts, id: github, onto: UUID()).isEmpty)
    }

    /// Applies changed accounts to a list, as the app model does.
    private func merging(_ changed: [Account], into list: [Account]) -> [Account] {
        var merged = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        for c in changed { merged[c.id] = c }
        return AccountList.sorted(Array(merged.values))
    }

    private func toggling(_ issuer: String, in list: [Account]) -> [Account] {
        let account = list.first { $0.issuer == issuer }!
        return merging([AccountList.togglingPin(account, in: list)], into: list)
    }

    @Test func unpinReturnsToOldPlace() {
        let pinned = toggling("Café", in: accounts)
        #expect(pinned.map(\.issuer) == ["Google", "Café", "GitHub", "AWS"])
        #expect(toggling("Café", in: pinned).map(\.issuer) == ["Google", "GitHub", "Café", "AWS"])
    }

    @Test func unpinReturnsToOldPlaceAfterReordering() {
        var list = toggling("Café", in: accounts)
        // Reorder both sections while Café is pinned.
        list = merging(AccountList.move(in: list, pinned: true, from: [1], to: 0), into: list)
        #expect(list.map(\.issuer) == ["Café", "Google", "GitHub", "AWS"])
        list = merging(AccountList.move(in: list, pinned: false, from: [1], to: 0), into: list)
        #expect(list.map(\.issuer) == ["Café", "Google", "AWS", "GitHub"])
        // Café keeps its slot: AWS and GitHub swapped around it.
        #expect(toggling("Café", in: list).map(\.issuer) == ["Google", "AWS", "Café", "GitHub"])
    }

    @Test func pinGoesLastAmongPinned() {
        #expect(toggling("AWS", in: toggling("GitHub", in: accounts)).map(\.issuer)
            == ["Google", "GitHub", "AWS", "Café"])
    }
}
