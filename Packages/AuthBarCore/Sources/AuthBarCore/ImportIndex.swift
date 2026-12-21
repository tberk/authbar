import Foundation

/// Index only non-secret fields. Compare the keys themselves in constant time.
struct ImportMatchKey: Hashable, Sendable {
    let issuer: String
    let name: String
    let parameters: OTPParameters

    init(issuer: String, name: String, parameters: OTPParameters) {
        self.issuer = issuer.folding(options: .caseInsensitive, locale: nil)
        self.name = name.folding(options: .caseInsensitive, locale: nil)
        self.parameters = parameters
    }
}

public struct ImportIndex: Sendable {
    private var groups: [ImportMatchKey: [ImportCandidate]] = [:]

    mutating func insert(_ candidate: ImportCandidate) -> Bool {
        let key = candidate.matchKey
        if let group = groups[key], group.contains(where: {
            $0.secret === candidate.secret || $0.secret.isEqual(to: candidate.secret)
        }) { return false }
        groups[key, default: []].append(candidate)
        return true
    }

    /// Keep the first occurrence within a file. Read each matching stored secret
    /// at most once, even when several candidates have the same label.
    /// The reader returns a fresh buffer, which is wiped after comparison.
    public static func duplicates(_ candidates: [ImportCandidate], in accounts: [Account],
                                  readSecret: (UUID) throws -> SensitiveBytes) throws -> Set<UUID> {
        var index = ImportIndex()
        var duplicates = Set<UUID>()
        for candidate in candidates {
            try Task.checkCancellation()
            if !index.insert(candidate) { duplicates.insert(candidate.id) }
        }
        for account in accounts {
            try Task.checkCancellation()
            let key = ImportMatchKey(issuer: account.issuer, name: account.name, parameters: account.parameters)
            guard let group = index.groups[key], !group.isEmpty else { continue }
            let secret = try readSecret(account.id)
            defer { secret.wipe() }
            if let match = group.firstIndex(where: { $0.secret.isEqual(to: secret) }) {
                duplicates.insert(group[match].id)
                index.groups[key]?.remove(at: match)
            }
        }
        return duplicates
    }
}
