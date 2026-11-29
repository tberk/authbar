import Foundation

/// A heap buffer for secret key material that is zeroed when released.
///
/// Swift value types (`Data`, `String`, `[UInt8]`) may be copied freely by the
/// runtime, leaving stray copies of a secret in memory. `SensitiveBytes` keeps
/// a single owned allocation and wipes it with `memset_s` (which the compiler
/// may not optimise away) on `wipe()` or `deinit`. Callers should keep these
/// short-lived: fetch, use, drop.
public final class SensitiveBytes: @unchecked Sendable {
    private var pointer: UnsafeMutableRawPointer?
    public private(set) var count: Int
    private let lock = NSLock()

    public init(count: Int) {
        self.count = count
        let p = UnsafeMutableRawPointer.allocate(byteCount: max(count, 1), alignment: 1)
        p.initializeMemory(as: UInt8.self, repeating: 0, count: max(count, 1))
        pointer = p
    }

    public convenience init<B: Collection>(bytes: B) where B.Element == UInt8 {
        self.init(count: bytes.count)
        let p = pointer!.assumingMemoryBound(to: UInt8.self)
        var i = 0
        for b in bytes { p[i] = b; i += 1 }
    }

    /// Copies the bytes out of `data` and then zeroes `data` in place.
    public convenience init(consuming data: inout Data) {
        self.init(bytes: data)
        data.resetBytes(in: 0..<data.count)
        data = Data()
    }

    public var isEmpty: Bool { count == 0 }

    public func withUnsafeBytes<R>(_ body: (UnsafeRawBufferPointer) throws -> R) rethrows -> R {
        lock.lock(); defer { lock.unlock() }
        guard let pointer else { return try body(UnsafeRawBufferPointer(start: nil, count: 0)) }
        return try body(UnsafeRawBufferPointer(start: pointer, count: count))
    }

    /// Constant-time comparison.
    public func isEqual(to other: SensitiveBytes) -> Bool {
        withUnsafeBytes { a in
            other.withUnsafeBytes { b in
                guard a.count == b.count else { return false }
                var diff: UInt8 = 0
                for i in 0..<a.count { diff |= a[i] ^ b[i] }
                return diff == 0
            }
        }
    }

    /// A `Data` copy for handing to system APIs (e.g. Keychain). The caller is
    /// responsible for wiping it after use with `Data.wipe()`.
    public func makeDataCopy() -> Data {
        withUnsafeBytes { Data($0) }
    }

    public func wipe() {
        lock.lock(); defer { lock.unlock() }
        guard let p = pointer else { return }
        _ = memset_s(p, max(count, 1), 0, max(count, 1))
        p.deallocate()
        pointer = nil
        count = 0
    }

    deinit { wipe() }
}

extension Data {
    /// Best-effort zeroing of a `Data` buffer holding sensitive bytes.
    public mutating func wipe() {
        guard !isEmpty else { return }
        resetBytes(in: 0..<count)
        self = Data()
    }
}
