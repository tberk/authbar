import AppKit
import AuthBarCore
import LocalAuthentication
import Testing
@testable import AuthBar

/// Exercises the real Keychain in an isolated service name, then cleans up.
@MainActor
struct KeychainStoreTests {
    static var hasKeychainAccessGroups: Bool {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        return SecTaskCopyValueForEntitlement(task, "keychain-access-groups" as CFString, nil) != nil
    }

    @Test func unreadableMetadataIsReportedAlongsideValidAccounts() throws {
        let account = Account(issuer: "Example", name: "work")
        func item(_ account: Account) throws -> [String: Any] {
            [kSecAttrGeneric as String: try JSONEncoder().encode(account),
             kSecAttrAccount as String: account.id.uuidString]
        }
        let good = try item(account)
        #expect(!KeychainStore.decodeAccounts([good]).hasUnreadableItems)
        #expect(!KeychainStore.decodeAccounts([]).hasUnreadableItems)
        var wrongID = good
        wrongID[kSecAttrAccount as String] = UUID().uuidString
        var invalid = account
        invalid.parameters.period = 0
        let badItems: [[String: Any]] = [[:], [kSecAttrGeneric as String: Data([0])], wrongID, try item(invalid)]
        for bad in badItems {
            let result = KeychainStore.decodeAccounts([good, bad])
            #expect(result.accounts == [account])
            #expect(result.hasUnreadableItems)
            #expect(KeychainStore.decodeAccounts([bad]).hasUnreadableItems)
        }
    }

    @Test func roundTripUpdateDelete() throws {
        let store = KeychainStore(service: "AuthBarTests.\(UUID().uuidString)")
        let context = LAContext()
        let key = SensitiveBytes(bytes: Array("12345678901234567890".utf8))
        var account = Account(issuer: "Example", name: "me@example.com",
                              parameters: .init(algorithm: .sha1, digits: 8))

        try store.add(account, secret: key, context: context)
        defer { try? store.delete(id: account.id, context: context) }

        #expect(try store.loadAccounts(context: context).accounts == [account])
        // A build signed with keychain-access-groups must never fall back.
        #expect(store.useDataProtection == Self.hasKeychainAccessGroups)

        if store.useDataProtection {
            // The secret is behind .userPresence: without authentication and
            // with prompts disallowed, the Keychain must refuse to release it.
            let locked = LAContext()
            locked.interactionNotAllowed = true
            let error = #expect(throws: KeychainError.self) {
                try store.secret(for: account.id, context: locked)
            }
            guard case .locked? = error else {
                Issue.record("expected .locked, got \(String(describing: error))")
                return
            }
        }

        // Shows the system Touch ID / password prompt on data-protection builds.
        let secret = try store.secret(for: account.id, context: context)
        #expect(secret.isEqual(to: key))
        #expect(TOTP.code(secret: secret, at: Date(timeIntervalSince1970: 59), parameters: account.parameters) == "94287082")
        secret.wipe()

        account.name = "renamed"
        account.isPinned = true
        try store.update(account, context: context)
        #expect(try store.loadAccounts(context: context).accounts.first?.name == "renamed")

        try store.delete(id: account.id, context: context)
        #expect(try store.loadAccounts(context: context).accounts.isEmpty)
    }

    @Test func clipboardClearsOnlyOwnCode() async throws {
        let pb = NSPasteboard.withUniqueName()
        defer { pb.releaseGlobally() }
        let clipboard = Clipboard(pasteboard: pb)
        clipboard.copy("123456", clearAfter: .milliseconds(50))
        #expect(pb.string(forType: .string) == "123456")
        #expect(pb.types?.contains(.init("org.nspasteboard.ConcealedType")) == true)
        try await Task.sleep(for: .milliseconds(200))
        #expect(pb.string(forType: .string) == nil)

        clipboard.copy("654321", clearAfter: .milliseconds(50))
        pb.clearContents()
        pb.setString("user text", forType: .string)
        try await Task.sleep(for: .milliseconds(200))
        #expect(pb.string(forType: .string) == "user text")
        pb.clearContents()
    }
}
