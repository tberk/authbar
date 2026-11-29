import Foundation

/// RFC 4648 Base32 decoding, tolerant of the formatting people paste:
/// lowercase, spaces, hyphens and missing `=` padding.
public enum Base32 {
    public enum Error: Swift.Error, Equatable { case invalidCharacter, empty }

    public static func decode(_ string: String) throws -> SensitiveBytes {
        var buffer: UInt64 = 0
        var bits = 0
        var out: [UInt8] = []
        out.reserveCapacity(string.utf8.count * 5 / 8)
        defer { out.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) } }

        var sawAny = false
        for c in string.utf8 {
            let v: UInt8
            switch c {
            case UInt8(ascii: "A")...UInt8(ascii: "Z"): v = c - UInt8(ascii: "A")
            case UInt8(ascii: "a")...UInt8(ascii: "z"): v = c - UInt8(ascii: "a")
            case UInt8(ascii: "2")...UInt8(ascii: "7"): v = c - UInt8(ascii: "2") + 26
            case UInt8(ascii: " "), UInt8(ascii: "-"), UInt8(ascii: "\t"), UInt8(ascii: "\n"), UInt8(ascii: "="):
                continue
            default:
                throw Error.invalidCharacter
            }
            sawAny = true
            buffer = (buffer << 5) | UInt64(v)
            bits += 5
            if bits >= 8 {
                bits -= 8
                out.append(UInt8((buffer >> UInt64(bits)) & 0xFF))
            }
        }
        buffer = 0
        guard sawAny, !out.isEmpty else { throw Error.empty }
        return SensitiveBytes(bytes: out)
    }

    static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".utf8)

    /// Encoding is only used by tests and for building otpauth URIs in tests;
    /// the app never displays or exports secrets.
    public static func encode(_ bytes: some Collection<UInt8>) -> String {
        var result: [UInt8] = []
        var buffer: UInt32 = 0
        var bits = 0
        for b in bytes {
            buffer = (buffer << 8) | UInt32(b)
            bits += 8
            while bits >= 5 {
                bits -= 5
                result.append(alphabet[Int((buffer >> UInt32(bits)) & 0x1F)])
            }
        }
        if bits > 0 {
            result.append(alphabet[Int((buffer << UInt32(5 - bits)) & 0x1F)])
        }
        return String(decoding: result, as: UTF8.self)
    }
}
