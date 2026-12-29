import AuthBarCore
import Foundation
import LocalAuthentication
import Security

enum KeychainError: LocalizedError {
    case status(OSStatus)
    case locked
    case authorizationRequired
    case extensionRefused
    case codeUnavailable
    case corruptItem
    case protectionUnavailable

    var errorDescription: String? {
        switch self {
        case .locked: String(localized: "AuthBar is locked.")
        case .authorizationRequired: String(localized: "Authenticate to manage your accounts. Try again.")
        case .extensionRefused:
            String(localized: "AuthBar couldn’t add 24 hours. The time you had left hasn’t changed. Try again.")
        case .codeUnavailable: String(localized: "No code is available for this time. Check your Mac’s clock.")
        case .corruptItem: String(localized: "A stored account could not be read.")
        case .protectionUnavailable:
            String(localized: "AuthBar couldn’t set up Keychain protection. The account wasn’t saved.")
        case .status(let s): (SecCopyErrorMessageString(s, nil) as String?) ?? String(localized: "Keychain error \(s).")
        }
    }
}

/// Stores each account as one generic-password item in the local Keychain:
/// the secret in `kSecValueData`, non-secret metadata (JSON) in `kSecAttrGeneric`.
///
/// - Never synchronizable (no iCloud Keychain), `ThisDeviceOnly` accessibility
///   so items are excluded from backups/migration to other devices.
/// - In the data-protection keychain the secret is additionally bound to
///   `.userPresence`, so it can only be read through an `LAContext` that has
///   passed Touch ID / password. AuthBar invalidates that context on lock.
/// - There is deliberately no API that returns secrets in bulk or as text.
final class KeychainStore: AccountStorage {
    private let service: String
    private let allowsLoginKeychain: Bool
    private let createAccessControl: () -> SecAccessControl?
    /// Ad-hoc signed local builds lack the entitlement the data-protection
    /// keychain needs; they fall back to the (still sandbox-scoped, local-only)
    /// file-based keychain. Signed builds always use data protection.
    private(set) var useDataProtection = true

    init(service: String = (Bundle.main.bundleIdentifier ?? "AuthBar") + ".totp",
         allowsLoginKeychain: Bool = KeychainStore.localFallbackAllowed,
         createAccessControl: @escaping () -> SecAccessControl? = {
             SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .userPresence, nil)
         }) {
        self.service = service
        self.allowsLoginKeychain = allowsLoginKeychain
        self.createAccessControl = createAccessControl
    }

    // MARK: - Reading

    struct LoadResult {
        var accounts: [Account] = []
        var hasUnreadableItems = false
    }

    func loadAccounts(context: LAContext) throws -> LoadResult {
        var query = baseQuery(context: context)
        query[kSecMatchLimit as String] = kSecMatchLimitAll
        query[kSecReturnAttributes as String] = true

        var result: CFTypeRef?
        let status = perform { SecItemCopyMatching(query.merging(self.dataProtectionAttribute) { $1 } as CFDictionary, &result) }
        if status == errSecItemNotFound { return LoadResult() }
        try check(status)

        guard let items = result as? [[String: Any]] else { throw KeychainError.corruptItem }
        return Self.decodeAccounts(items)
    }

    /// Keep usable accounts available, but never silently omit an unreadable item.
    static func decodeAccounts(_ items: [[String: Any]]) -> LoadResult {
        let decoder = JSONDecoder()
        var result = LoadResult()
        for item in items {
            guard let meta = item[kSecAttrGeneric as String] as? Data,
                  let account = try? decoder.decode(Account.self, from: meta),
                  item[kSecAttrAccount as String] as? String == account.id.uuidString,
                  account.parameters.isValid else {
                result.hasUnreadableItems = true
                continue
            }
            result.accounts.append(account)
        }
        return result
    }

    /// Fetches one secret. The caller must `wipe()` it as soon as it is used.
    func secret(for id: UUID, context: LAContext) throws -> SensitiveBytes {
        var query = baseQuery(context: context)
        query[kSecAttrAccount as String] = id.uuidString
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnData as String] = true

        var result: CFTypeRef?
        let status = perform { SecItemCopyMatching(query.merging(self.dataProtectionAttribute) { $1 } as CFDictionary, &result) }
        try check(status)
        guard var data = result as? Data, !data.isEmpty else { throw KeychainError.corruptItem }
        return SensitiveBytes(consuming: &data)
    }

    // MARK: - Writing

    func add(_ account: Account, secret: SensitiveBytes, context: LAContext) throws {
        var data = secret.makeDataCopy()
        defer { data.wipe() }

        var attributes = baseQuery(context: context)
        attributes[kSecAttrAccount as String] = account.id.uuidString
        attributes[kSecAttrLabel as String] = "AuthBar"
        attributes[kSecAttrGeneric as String] = try JSONEncoder().encode(account)
        attributes[kSecValueData as String] = data

        let status = try perform {
            var attrs = attributes.merging(self.dataProtectionAttribute) { $1 }
            if self.useDataProtection {
                guard let access = self.createAccessControl() else { throw KeychainError.protectionUnavailable }
                attrs[kSecAttrAccessControl as String] = access
            } else {
                attrs[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            }
            return SecItemAdd(attrs as CFDictionary, nil)
        }
        try check(status)
    }

    /// Updates non-secret metadata (name, issuer, pin, order).
    func update(_ account: Account, context: LAContext) throws {
        var query = baseQuery(context: context)
        query[kSecAttrAccount as String] = account.id.uuidString
        let changes: [String: Any] = [kSecAttrGeneric as String: try JSONEncoder().encode(account)]
        let status = perform {
            SecItemUpdate(query.merging(self.dataProtectionAttribute) { $1 } as CFDictionary, changes as CFDictionary)
        }
        try check(status)
    }

    func delete(id: UUID, context: LAContext) throws {
        var query = baseQuery(context: context)
        query[kSecAttrAccount as String] = id.uuidString
        let status = perform { SecItemDelete(query.merging(self.dataProtectionAttribute) { $1 } as CFDictionary) }
        if status != errSecItemNotFound { try check(status) }
    }

    // MARK: - Helpers

    private func baseQuery(context: LAContext) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
            kSecUseAuthenticationContext as String: context,
        ]
    }

    private var dataProtectionAttribute: [String: Any] {
        useDataProtection ? [kSecUseDataProtectionKeychain as String: true] : [:]
    }

    /// Never change stores on an entitlement error in a provisioned build.
    /// A failed entitlement lookup must not authorize the local fallback either.
    private static let localFallbackAllowed: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        // The signed app ID and app groups also grant Keychain access groups.
        let keys = ["keychain-access-groups", "com.apple.application-identifier", "com.apple.security.application-groups"]
        let values = SecTaskCopyValuesForEntitlements(task, keys as CFArray, nil)
        return permitsLoginKeychain(entitlements: values as? [String: Any])
    }()

    static func permitsLoginKeychain(entitlements: [String: Any]?) -> Bool {
        entitlements?.isEmpty == true
    }

    func perform(_ call: () throws -> OSStatus) rethrows -> OSStatus {
        let status = try call()
        if status == errSecMissingEntitlement, useDataProtection, allowsLoginKeychain {
            useDataProtection = false
            return try call()
        }
        return status
    }

    private func check(_ status: OSStatus) throws {
        switch status {
        case errSecSuccess: return
        case errSecInteractionNotAllowed, errSecAuthFailed, errSecUserCanceled: throw KeychainError.locked
        default: throw KeychainError.status(status)
        }
    }
}
