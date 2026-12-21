import AppKit
import AuthBarCore
import LocalAuthentication
import Testing
@testable import AuthBar

/// Script the system prompt and use synthetic accounts only. No Touch ID,
/// application Keychain items or general pasteboard are involved.
private final class TestContext: LAContext {
    let prompt: @Sendable () async throws -> Bool

    init(prompt: @escaping @Sendable () async throws -> Bool = { true }) {
        self.prompt = prompt
        super.init()
    }

    override func evaluatePolicy(_ policy: LAPolicy, localizedReason: String) async throws -> Bool {
        #expect(policy == .deviceOwnerAuthentication)
        return try await prompt()
    }
}

private final class TestStore: AccountStorage {
    private var accounts: [Account]
    private var failSecondWrite: Bool

    init(_ accounts: [Account] = [], failSecondWrite: Bool = false) {
        self.accounts = accounts
        self.failSecondWrite = failSecondWrite
    }

    func loadAccounts(context: LAContext) throws -> KeychainStore.LoadResult {
        #expect(context.interactionNotAllowed)
        return .init(accounts: accounts)
    }

    func secret(for id: UUID, context: LAContext) throws -> SensitiveBytes {
        #expect(context.interactionNotAllowed)
        guard accounts.contains(where: { $0.id == id }) else { throw KeychainError.corruptItem }
        return SensitiveBytes(bytes: [1, 2, 3])
    }

    func add(_ account: Account, secret: SensitiveBytes, context: LAContext) throws {
        if failSecondWrite && accounts.count == 1 {
            failSecondWrite = false
            throw KeychainError.corruptItem
        }
        accounts.append(account)
    }

    func update(_ account: Account, context: LAContext) throws {
        accounts = accounts.map { $0.id == account.id ? account : $0 }
    }

    func delete(id: UUID, context: LAContext) throws {
        accounts.removeAll { $0.id == id }
    }
}

@MainActor
struct KeychainSessionTests {
    @Test func sessionRequiresAuthenticationAndCannotBeReusedAfterLock() async throws {
        let session = KeychainSession(context: TestContext(), store: TestStore())
        await #expect(throws: KeychainError.self) { try await session.loadAccounts() }
        try await session.authenticate(reason: "test")
        #expect(try await session.loadAccounts().accounts.isEmpty)
        session.invalidate()
        await #expect(throws: KeychainError.self) { try await session.loadAccounts() }
        await #expect(throws: KeychainError.self) { try await session.authenticate(reason: "test") }
    }

    @Test func lockDuringPromptDiscardsLateSuccess() async {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (responses, response) = AsyncStream.makeStream(of: Bool.self)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext {
                start.yield()
                var iterator = responses.makeAsyncIterator()
                return await iterator.next() ?? false
            }, store: TestStore())
        })
        let attempt = Task { await model.unlock() }
        var events = started.makeAsyncIterator()
        await events.next()
        model.lock()
        response.yield(true)
        #expect(await !attempt.value)
        #expect(model.lockState == .locked)
        #expect(model.accounts.isEmpty)
    }

    @Test func partialImportCanBeRetriedWithoutDuplicates() async throws {
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore(failSecondWrite: true))
        })
        #expect(await model.unlock())
        defer { model.lock() }
        let candidates = ["one", "two"].map {
            ImportCandidate(issuer: "Example", name: $0, parameters: .standard, secret: SensitiveBytes(bytes: [1, 2, 3]))
        }
        await #expect(throws: KeychainError.self) { try await model.importAccounts(candidates) }
        #expect(model.accounts.map(\.name) == ["one"])
        #expect(candidates.allSatisfy { !$0.secret.isEmpty })
        #expect(try await model.existingDuplicates(among: candidates) == [candidates[0].id])
        let result = try await model.importAccounts(candidates)
        #expect(result.added == 1 && result.skipped == 1)
        #expect(model.accounts.map(\.name) == ["one", "two"])
        #expect(candidates.allSatisfy { $0.secret.isEmpty })
    }

    @Test func panelCloseDropsCodesAndCancelsPendingCopy() async throws {
        let pb = NSPasteboard.withUniqueName()
        defer { pb.releaseGlobally() }
        let account = Account(issuer: "Sample", name: "work")
        let model = AppModel(clipboard: Clipboard(pasteboard: pb), makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]))
        })
        #expect(await model.unlock())
        defer { model.lock() }
        model.surfaceDidAppear(isPanel: true)
        #expect(await model.loadCode(for: account) != nil)
        model.copyCode(for: account) { Issue.record("Copied after panel close") }
        model.surfaceDidDisappear(isPanel: true)
        model.surfaceDidAppear(isPanel: true)
        await Task.yield()
        #expect(model.cachedCode(for: account, at: .now) == nil)
        #expect(pb.string(forType: .string) == nil)
        #expect(model.copiedAccountID == nil)
    }

    @Test func failedClipboardWriteKeepsPanelOpenAndAllowsRetry() async throws {
        let pb = NSPasteboard.withUniqueName()
        defer { pb.releaseGlobally() }
        var attempts = 0
        let clipboard = Clipboard(pasteboard: pb) { board, item in
            attempts += 1
            return attempts > 1 && board.writeObjects([item])
        }
        let account = Account(issuer: "Sample", name: "work")
        let model = AppModel(clipboard: clipboard, makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]))
        })
        #expect(await model.unlock())
        defer { model.lock() }
        model.surfaceDidAppear(isPanel: true)
        model.copyCode(for: account) { Issue.record("Reported a failed write as copied") }
        for _ in 0..<100 where model.errorMessage == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(model.errorMessage != nil)
        #expect(model.copiedAccountID == nil)
        #expect(pb.string(forType: .string) == nil)
        model.errorMessage = nil
        var copied = false
        model.copyCode(for: account) { copied = true }
        for _ in 0..<100 where !copied { try await Task.sleep(for: .milliseconds(10)) }
        #expect(copied)
        #expect(model.copiedAccountID == account.id)
        #expect(model.errorMessage == nil)
    }

    @Test func copiesCurrentCodeAndClearsCacheOnLock() async throws {
        let pb = NSPasteboard.withUniqueName()
        defer { pb.releaseGlobally() }
        let account = Account(issuer: "Sample", name: "work")
        let model = AppModel(clipboard: Clipboard(pasteboard: pb), makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]))
        })
        #expect(await model.unlock())
        model.surfaceDidAppear(isPanel: true)
        let before = Date.now
        model.copyCode(for: account) {}
        for _ in 0..<100 where model.copiedAccountID == nil { try await Task.sleep(for: .milliseconds(10)) }
        let after = Date.now
        let key = SensitiveBytes(bytes: [1, 2, 3])
        let correct = [before, after].contains { date in
            TOTP.code(secret: key, at: date, parameters: account.parameters) == pb.string(forType: .string)
        }
        #expect(correct)
        #expect(model.copiedAccountID == account.id)
        model.lock()
        #expect(model.cachedCode(for: account, at: after) == nil)
        #expect(model.copiedAccountID == nil)
    }

    @Test func exportUsesFreshSessionAndCanWipeItsPayloads() async throws {
        let account = Account(issuer: "Sample", name: "work")
        var count = 0
        let model = AppModel(makeSession: {
            count += 1
            return KeychainSession(context: TestContext(), store: TestStore([account]))
        })
        #expect(await model.unlock())
        defer { model.lock() }
        var codes = try await model.makeGoogleExport(allowPartial: false)
        #expect(codes.codes.count == 1)
        codes.wipe()
        #expect(codes.codes.isEmpty)
        let passphrase = UUID().uuidString
        var file = try await model.makeBackup(passphrase: passphrase, allowPartial: false)
        defer { file.wipe() }
        let restored = try Backup.decrypt(file, passphrase: passphrase)
        #expect(restored.candidates.map(\.name) == [account.name])
        #expect(count == 3)
    }

    @Test func keepOpenRequiresFreshAuthenticationAndEndsOnUserSwitch() async {
        var count = 0
        let model = AppModel(makeSession: {
            count += 1
            return KeychainSession(context: TestContext(), store: TestStore())
        })
        #expect(await model.unlock())
        #expect(await model.startKeepOpen())
        #expect(count == 2)
        model.systemDidLock(.away)
        #expect(model.isUnlocked)
        #expect(model.keepOpenUntil != nil)
        model.systemDidLock(.userSwitch)
        #expect(!model.isUnlocked)
        #expect(model.keepOpenUntil == nil)
    }

    @Test func cancelledExportCannotPublishEvenIfPromptSucceeds() async throws {
        let account = Account(issuer: "Sample", name: "work")
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (responses, response) = AsyncStream.makeStream(of: Bool.self)
        var count = 0
        let model = AppModel(makeSession: {
            count += 1
            let context = count == 1 ? TestContext() : TestContext {
                start.yield()
                var iterator = responses.makeAsyncIterator()
                // Even if cancelling the task ends the stream, simulate a prompt
                // which still reports success.
                return await iterator.next() ?? true
            }
            return KeychainSession(context: context, store: TestStore([account]))
        })
        #expect(await model.unlock())
        defer { model.lock() }
        let attempt = Task { try await model.makeGoogleExport(allowPartial: false) }
        var events = started.makeAsyncIterator()
        await events.next()
        attempt.cancel()
        response.yield(true)
        await #expect(throws: CancellationError.self) { try await attempt.value }
        #expect(count == 2)
        #expect(model.isUnlocked)
    }
}
