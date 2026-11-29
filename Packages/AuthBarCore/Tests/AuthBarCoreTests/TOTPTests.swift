import Foundation
import Testing
@testable import AuthBarCore

/// RFC 6238 Appendix B test vectors.
struct TOTPTests {
    static let sha1Key = SensitiveBytes(bytes: Array("12345678901234567890".utf8))
    static let sha256Key = SensitiveBytes(bytes: Array("12345678901234567890123456789012".utf8))
    static let sha512Key = SensitiveBytes(bytes: Array("1234567890123456789012345678901234567890123456789012345678901234".utf8))

    struct Vector: Sendable {
        let time: TimeInterval
        let sha1: String
        let sha256: String
        let sha512: String
    }

    static let vectors: [Vector] = [
        .init(time: 59, sha1: "94287082", sha256: "46119246", sha512: "90693936"),
        .init(time: 1111111109, sha1: "07081804", sha256: "68084774", sha512: "25091201"),
        .init(time: 1111111111, sha1: "14050471", sha256: "67062674", sha512: "99943326"),
        .init(time: 1234567890, sha1: "89005924", sha256: "91819424", sha512: "93441116"),
        .init(time: 2000000000, sha1: "69279037", sha256: "90698825", sha512: "38618901"),
        .init(time: 20000000000, sha1: "65353130", sha256: "77737706", sha512: "47863826"),
    ]

    @Test(arguments: vectors)
    func rfc6238(_ v: Vector) {
        let date = Date(timeIntervalSince1970: v.time)
        #expect(TOTP.code(secret: Self.sha1Key, at: date, parameters: .init(algorithm: .sha1, digits: 8)) == v.sha1)
        #expect(TOTP.code(secret: Self.sha256Key, at: date, parameters: .init(algorithm: .sha256, digits: 8)) == v.sha256)
        #expect(TOTP.code(secret: Self.sha512Key, at: date, parameters: .init(algorithm: .sha512, digits: 8)) == v.sha512)
    }

    @Test func sixDigitsIsSuffixOfEight() {
        let date = Date(timeIntervalSince1970: 1111111109)
        #expect(TOTP.code(secret: Self.sha1Key, at: date, parameters: .standard) == "081804")
    }

    /// RFC 4226 Appendix D HOTP values exercise the truncation directly.
    @Test func rfc4226Truncation() {
        let expected = ["755224", "287082", "359152", "969429", "338314", "254676", "287922", "162583", "399871", "520489"]
        for (i, code) in expected.enumerated() {
            #expect(TOTP.code(secret: Self.sha1Key, counter: UInt64(i), parameters: .standard) == code)
        }
    }

    @Test func countdown() {
        #expect(TOTP.secondsRemaining(at: Date(timeIntervalSince1970: 59), period: 30) == 1)
        #expect(TOTP.secondsRemaining(at: Date(timeIntervalSince1970: 60), period: 30) == 30)
        #expect(TOTP.counter(at: Date(timeIntervalSince1970: 59), period: 30) == 1)
    }
}

struct Base32Tests {
    @Test func roundTrip() throws {
        let bytes = Array("12345678901234567890".utf8)
        let encoded = Base32.encode(bytes)
        #expect(encoded == "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ")
        let decoded = try Base32.decode(encoded)
        decoded.withUnsafeBytes { #expect(Array($0) == bytes) }
    }

    @Test func tolerantInput() throws {
        let decoded = try Base32.decode("gezd gnbv-gy3t qojq====")
        decoded.withUnsafeBytes { #expect(Array($0) == Array("1234567890".utf8)) }
    }

    @Test func rejectsInvalid() {
        #expect(throws: Base32.Error.invalidCharacter) { try Base32.decode("ABC1") }
        #expect(throws: Base32.Error.empty) { try Base32.decode("  ") }
    }

    @Test func wipeZeroesBuffer() {
        let s = SensitiveBytes(bytes: [1, 2, 3])
        s.wipe()
        #expect(s.count == 0)
        #expect(s.withUnsafeBytes { $0.count } == 0)
    }
}
