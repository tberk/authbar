import CryptoKit
import Foundation

extension KeepOpen {
    /// Only the codes whose periods intersect the authorized window. The
    /// short-lived HMAC key is gone before this initializer returns.
    public struct Codes: Sendable {
        public let parameters: OTPParameters
        private let end: Date
        private let first: UInt64
        private let key = SymmetricKey(size: .bits256)
        private let sealed: AES.GCM.SealedBox

        public init?(secret: SensitiveBytes, parameters: OTPParameters, from start: Date, until end: Date,
                     checkAccess: () throws -> Void = {}) throws {
            guard parameters.isValid, !secret.isEmpty, start < end,
                  start.timeIntervalSince1970 >= 0, end <= .distantFuture,
                  end <= start.addingTimeInterval(KeepOpen.duration) else { return nil }
            self.parameters = parameters
            self.end = end
            let first = TOTP.counter(at: start, period: parameters.period)
            self.first = first
            // The final period is included only if it begins before the deadline.
            let limit = UInt64(ceil(end.timeIntervalSince1970 / Double(parameters.period)))
            guard limit > first else { return nil }
            let hmacKey = secret.withUnsafeBytes { SymmetricKey(data: $0) }
            var values = Data(count: Int(limit - first) * MemoryLayout<UInt32>.size)
            defer { values.wipe() }
            try values.withUnsafeMutableBytes { buffer in
                for counter in first..<limit {
                    try Task.checkCancellation()
                    if counter.isMultiple(of: 64) { try checkAccess() }
                    let value = TOTP.value(key: hmacKey, counter: counter, parameters: parameters)
                    buffer.storeBytes(of: value, toByteOffset: Int(counter - first) * MemoryLayout<UInt32>.size,
                                      as: UInt32.self)
                }
            }
            sealed = try AES.GCM.seal(values, using: key)
        }

        public func code(at date: Date) throws -> String? {
            // A small backward clock correction may still be in the first
            // authorized period. Never substitute its code for an earlier one.
            guard date.timeIntervalSince1970 >= 0, date < end else { return nil }
            let counter = TOTP.counter(at: date, period: parameters.period)
            guard counter >= first else { return nil }
            let index = counter - first
            var values = try AES.GCM.open(sealed, using: key)
            defer { values.wipe() }
            let offset = Int(index) * MemoryLayout<UInt32>.size
            guard offset + MemoryLayout<UInt32>.size <= values.count else { return nil }
            let value = values.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }
            return TOTP.format(value, digits: parameters.digits)
        }
    }
}
