import Foundation

public enum OTPAlgorithm: String, Codable, Sendable, CaseIterable, Identifiable {
    case sha1 = "SHA1"
    case sha256 = "SHA256"
    case sha512 = "SHA512"

    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .sha1: "SHA-1"
        case .sha256: "SHA-256"
        case .sha512: "SHA-512"
        }
    }
}

public struct OTPParameters: Codable, Sendable, Hashable {
    public static let allowedDigits = [6, 8]
    public static let allowedPeriods = 10...300

    public var algorithm: OTPAlgorithm
    public var digits: Int
    public var period: Int

    public init(algorithm: OTPAlgorithm = .sha1, digits: Int = 6, period: Int = 30) {
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
    }

    public static let standard = OTPParameters()

    public var isValid: Bool {
        Self.allowedDigits.contains(digits) && Self.allowedPeriods.contains(period)
    }
}
