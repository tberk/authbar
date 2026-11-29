import Foundation

/// Minimal protobuf wire-format reader, enough for Google Authenticator's
/// migration payload. Rejects malformed input instead of guessing.
struct ProtobufReader {
    enum Error: Swift.Error { case truncated, malformedVarint, unsupportedWireType(UInt64) }

    enum Value {
        case varint(UInt64)
        case bytes(ArraySlice<UInt8>)
        case fixed
    }

    private let bytes: ArraySlice<UInt8>
    private var index: Int

    init(_ bytes: ArraySlice<UInt8>) {
        self.bytes = bytes
        self.index = bytes.startIndex
    }

    var isAtEnd: Bool { index >= bytes.endIndex }

    mutating func next() throws -> (field: UInt64, value: Value) {
        let key = try readVarint()
        let field = key >> 3
        switch key & 0x7 {
        case 0: return (field, .varint(try readVarint()))
        case 1: try skip(8); return (field, .fixed)
        case 2:
            let length = try readVarint()
            guard length <= UInt64(bytes.endIndex - index) else { throw Error.truncated }
            let start = index
            index += Int(length)
            return (field, .bytes(bytes[start..<index]))
        case 5: try skip(4); return (field, .fixed)
        case let t: throw Error.unsupportedWireType(t)
        }
    }

    private mutating func skip(_ n: Int) throws {
        guard bytes.endIndex - index >= n else { throw Error.truncated }
        index += n
    }

    private mutating func readVarint() throws -> UInt64 {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            guard index < bytes.endIndex else { throw Error.truncated }
            let b = bytes[index]
            index += 1
            result |= UInt64(b & 0x7F) << shift
            if b & 0x80 == 0 { return result }
            shift += 7
            if shift >= 64 { throw Error.malformedVarint }
        }
    }
}

/// Minimal protobuf wire-format writer. The buffer may hold secrets, so the
/// owner must call `wipe()` once the bytes have been used.
struct ProtobufWriter {
    private(set) var bytes: [UInt8] = []

    /// Reserving up front avoids reallocations that would leave unwiped copies behind.
    mutating func reserve(_ capacity: Int) { bytes.reserveCapacity(capacity) }

    mutating func varint(_ v: UInt64) {
        var v = v
        while v >= 0x80 { bytes.append(UInt8(v & 0x7F) | 0x80); v >>= 7 }
        bytes.append(UInt8(v))
    }

    mutating func field(_ number: UInt64, varint value: UInt64) {
        varint(number << 3)
        varint(value)
    }

    mutating func field(_ number: UInt64, bytes value: some Collection<UInt8>) {
        varint(number << 3 | 2)
        varint(UInt64(value.count))
        bytes.append(contentsOf: value)
    }

    mutating func field(_ number: UInt64, string value: String) {
        field(number, bytes: Array(value.utf8))
    }

    mutating func wipe() {
        bytes.withUnsafeMutableBytes { _ = memset_s($0.baseAddress, $0.count, 0, $0.count) }
        bytes = []
    }
}
