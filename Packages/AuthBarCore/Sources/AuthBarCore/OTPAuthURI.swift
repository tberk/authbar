import Foundation

/// Parses standard `otpauth://totp/...` setup URIs
/// (https://github.com/google/google-authenticator/wiki/Key-Uri-Format).
public enum OTPAuthURI {
    /// The app gives each case a message in the user's language.
    public enum Error: Swift.Error, Equatable {
        case notOTPAuth
        case unsupportedType(String)
        case missingSecret
        case invalidSecret
        case unsupportedAlgorithm(String)
        case invalidDigits
        case invalidPeriod
    }

    public static func parse(_ string: String) throws -> ImportCandidate {
        guard let components = URLComponents(string: string),
              components.scheme?.lowercased() == "otpauth",
              let type = components.host
        else { throw Error.notOTPAuth }
        guard type.lowercased() == "totp" else { throw Error.unsupportedType(type) }

        var items: [String: String] = [:]
        for item in components.queryItems ?? [] {
            items[item.name.lowercased()] = item.value
        }

        guard let secretString = items["secret"], !secretString.isEmpty else { throw Error.missingSecret }
        let secret: SensitiveBytes
        do { secret = try Base32.decode(secretString) } catch { throw Error.invalidSecret }

        var parameters = OTPParameters.standard
        if let alg = items["algorithm"] {
            guard let a = OTPAlgorithm(rawValue: alg.uppercased()) else { throw Error.unsupportedAlgorithm(alg) }
            parameters.algorithm = a
        }
        if let d = items["digits"] {
            guard let v = Int(d), OTPParameters.allowedDigits.contains(v) else { throw Error.invalidDigits }
            parameters.digits = v
        }
        if let p = items["period"] {
            guard let v = Int(p), OTPParameters.allowedPeriods.contains(v) else { throw Error.invalidPeriod }
            parameters.period = v
        }

        // Path is "/Issuer:account" or "/account"; URLComponents.path is percent-decoded.
        var label = components.path
        if label.hasPrefix("/") { label.removeFirst() }
        let (labelIssuer, name) = splitLabel(label)
        let issuer = items["issuer"].flatMap { $0.isEmpty ? nil : $0 } ?? labelIssuer
        return ImportCandidate(issuer: issuer, name: name, parameters: parameters, secret: secret)
    }

    /// Splits "Issuer:account" into its parts; a plain label is the account name.
    static func splitLabel(_ label: String) -> (issuer: String, name: String) {
        guard let colon = label.firstIndex(of: ":") else { return ("", label) }
        let issuer = label[..<colon].trimmingCharacters(in: .whitespaces)
        let name = label[label.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        return (issuer, name)
    }
}
