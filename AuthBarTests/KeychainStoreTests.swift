import AppKit
import AuthBarCore
import LocalAuthentication
import Testing
@testable import AuthBar

/// Exercises the real Keychain in an isolated service name, then cleans up.
@MainActor
struct KeychainStoreTests {
    @Test func roundTripUpdateDelete() throws {
        let store = KeychainStore(service: "AuthBarTests.\(UUID().uuidString)")
        let context = LAContext()
        let key = SensitiveBytes(bytes: Array("12345678901234567890".utf8))
        var account = Account(issuer: "Example", name: "me@example.com",
                              parameters: .init(algorithm: .sha1, digits: 8))

        try store.add(account, secret: key, context: context)
        defer { try? store.delete(id: account.id, context: context) }

        #expect(try store.loadAccounts(context: context) == [account])

        let secret = try store.secret(for: account.id, context: context)
        #expect(secret.isEqual(to: key))
        #expect(TOTP.code(secret: secret, at: Date(timeIntervalSince1970: 59), parameters: account.parameters) == "94287082")
        secret.wipe()

        account.name = "renamed"
        account.isPinned = true
        try store.update(account, context: context)
        #expect(try store.loadAccounts(context: context).first?.name == "renamed")

        try store.delete(id: account.id, context: context)
        #expect(try store.loadAccounts(context: context).isEmpty)
    }

    @Test func clipboardClearsOnlyOwnCode() async throws {
        let clipboard = Clipboard()
        clipboard.copy("123456", clearAfter: .milliseconds(50))
        let pb = NSPasteboard.general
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
