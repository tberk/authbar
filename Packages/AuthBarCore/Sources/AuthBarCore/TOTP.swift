import CryptoKit
import Foundation

/// Time-based one-time passwords per RFC 6238 (on top of HOTP, RFC 4226).
public enum TOTP {
    public static func counter(at date: Date, period: Int) -> UInt64 {
        let seconds = max(0, date.timeIntervalSince1970)
        return UInt64(seconds) / UInt64(period)
    }

    /// Seconds left in the current window, in `1...period`.
    public static func secondsRemaining(at date: Date, period: Int) -> Int {
        let seconds = Int64(max(0, date.timeIntervalSince1970))
        return period - Int(seconds % Int64(period))
    }

    public static func code(secret: SensitiveBytes, at date: Date, parameters: OTPParameters) -> String {
        code(secret: secret, counter: counter(at: date, period: parameters.period), parameters: parameters)
    }

    public static func code(secret: SensitiveBytes, counter: UInt64, parameters: OTPParameters) -> String {
        let key = secret.withUnsafeBytes { SymmetricKey(data: $0) }
        return format(value(key: key, counter: counter, parameters: parameters), digits: parameters.digits)
    }

    static func value(key: SymmetricKey, counter: UInt64, parameters: OTPParameters) -> UInt32 {
        var message = counter.bigEndian
        let value: UInt32 = withUnsafeBytes(of: &message) { bytes in
            switch parameters.algorithm {
            case .sha1: return truncate(HMAC<Insecure.SHA1>.authenticationCode(for: bytes, using: key))
            case .sha256: return truncate(HMAC<SHA256>.authenticationCode(for: bytes, using: key))
            case .sha512: return truncate(HMAC<SHA512>.authenticationCode(for: bytes, using: key))
            }
        }
        var modulo: UInt32 = 1
        for _ in 0..<parameters.digits { modulo *= 10 }
        return value % modulo
    }

    static func format(_ value: UInt32, digits: Int) -> String {
        let text = String(value)
        return String(repeating: "0", count: max(0, digits - text.count)) + text
    }

    /// Dynamic truncation (RFC 4226 §5.3).
    private static func truncate<M: MessageAuthenticationCode>(_ mac: M) -> UInt32 {
        mac.withUnsafeBytes { bytes in
            let offset = Int(bytes[bytes.count - 1] & 0x0F)
            return (UInt32(bytes[offset] & 0x7F) << 24)
                | (UInt32(bytes[offset + 1]) << 16)
                | (UInt32(bytes[offset + 2]) << 8)
                | UInt32(bytes[offset + 3])
        }
    }
}
