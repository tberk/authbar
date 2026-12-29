import AppKit
import AuthBarCore
import LocalAuthentication
import Synchronization
import Testing
@testable import AuthBar

/// Script the system prompt and use synthetic accounts only. No Touch ID,
/// application Keychain items or general pasteboard are involved.
final class TestContext: LAContext {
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

final class TestStore: AccountStorage {
    enum Operation: CaseIterable, Sendable { case load, read, add, update, delete }
    private let before: @Sendable (Operation) throws -> Void
    private var accounts: [Account]
    private var failSecondWrite: Bool
    private let partial: Bool

    init(_ accounts: [Account] = [], failSecondWrite: Bool = false, partial: Bool = false,
         before: @escaping @Sendable (Operation) throws -> Void = { _ in }) {
        self.accounts = accounts
        self.failSecondWrite = failSecondWrite
        self.partial = partial
        self.before = before
    }

    func loadAccounts(context: LAContext) throws -> KeychainStore.LoadResult {
        #expect(context.interactionNotAllowed)
        try before(.load)
        return .init(accounts: accounts, hasUnreadableItems: partial)
    }

    func secret(for id: UUID, context: LAContext) throws -> SensitiveBytes {
        #expect(context.interactionNotAllowed)
        try before(.read)
        guard accounts.contains(where: { $0.id == id }) else { throw KeychainError.corruptItem }
        return SensitiveBytes(bytes: [1, 2, 3])
    }

    func add(_ account: Account, secret: SensitiveBytes, context: LAContext) throws {
        try before(.add)
        if failSecondWrite && accounts.count == 1 {
            failSecondWrite = false
            throw KeychainError.corruptItem
        }
        accounts.append(account)
    }

    func update(_ account: Account, context: LAContext) throws {
        try before(.update)
        accounts = accounts.map { $0.id == account.id ? account : $0 }
    }

    func delete(id: UUID, context: LAContext) throws {
        try before(.delete)
        accounts.removeAll { $0.id == id }
    }
}

/// Hold one synchronous store call while the main actor starts another operation.
final class StoreGate: Sendable {
    private enum State { case idle, armed, paused }
    private let state = Mutex(State.idle)
    private let resume = DispatchSemaphore(value: 0)

    func arm() { state.withLock { $0 = .armed } }

    func pause() {
        let shouldPause = state.withLock {
            guard $0 == .armed else { return false }
            $0 = .paused
            return true
        }
        guard shouldPause else { return }
        if resume.wait(timeout: .now() + 5) == .timedOut { Issue.record("Store gate timed out") }
    }

    func waitForCall() async throws {
        for _ in 0..<200 {
            if state.withLock({ $0 == .paused }) { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record("Expected a store call")
    }

    func release() { resume.signal() }
}

@MainActor
struct KeychainSessionTests {
    @Test(arguments: TestStore.Operation.allCases)
    func expiredAuthorizationLocksActiveSession(operation: TestStore.Operation) async throws {
        let account = Account(issuer: "Example", name: "work")
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == operation { throw KeychainError.locked }
            })
        })
        let unlocked = await model.unlock()
        #expect(unlocked == (operation != .load))
        let candidate = ImportCandidate(issuer: account.issuer, name: operation == .add ? "home" : account.name,
                                        parameters: .standard, secret: SensitiveBytes(bytes: [1, 2, 3]))
        switch operation {
        case .load: break
        case .read:
            await #expect(throws: CancellationError.self) { try await model.existingDuplicates(among: [candidate]) }
        case .add:
            await #expect(throws: CancellationError.self) { try await model.importAccounts([candidate]) }
        case .update: model.togglePin(account)
        case .delete: model.delete(account)
        }
        for _ in 0..<100 where model.isEditingAccounts { try await Task.sleep(for: .milliseconds(10)) }
        #expect(model.lockState == .locked)
        #expect(model.accounts.isEmpty)
        #expect(model.errorMessage == nil)
    }

    @Test func staleAuthorizationFailureDoesNotLockNewSession() async throws {
        let account = Account(issuer: "Example", name: "work")
        let gate = StoreGate()
        gate.arm()
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read { gate.pause(); throw KeychainError.locked }
            })
        })
        #expect(await model.unlock())
        model.surfaceDidAppear(isPanel: true)
        let attempt = Task { await model.loadCode(for: account) }
        try await gate.waitForCall()
        model.lock()
        #expect(await model.unlock())
        gate.release()
        #expect(await attempt.value == nil)
        #expect(model.isUnlocked)
        #expect(model.errorMessage == nil)
        model.lock()
    }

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

    @Test func secondCopyCancelsFirstCloseEvenDuringSlowRead() async throws {
        let pb = NSPasteboard.withUniqueName()
        defer { pb.releaseGlobally() }
        let first = Account(issuer: "Example", name: "one")
        let second = Account(issuer: "Example", name: "two", parameters: .init(digits: 8))
        let gate = StoreGate()
        let model = AppModel(clipboard: Clipboard(pasteboard: pb), makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([first, second]) {
                if $0 == .read { gate.pause() }
            })
        })
        #expect(await model.unlock())
        defer { model.lock() }
        model.surfaceDidAppear(isPanel: true)
        var closed: [UUID] = []
        model.copyCode(for: first) { closed.append(first.id) }
        for _ in 0..<100 where model.copiedAccountID == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(model.copiedAccountID == first.id)
        gate.arm()
        model.copyCode(for: second) { closed.append(second.id) }
        #expect(model.copiedAccountID == nil)
        try await gate.waitForCall()
        try await Task.sleep(for: .milliseconds(500))
        #expect(closed.isEmpty)
        gate.release()
        for _ in 0..<150 where closed.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
        #expect(closed == [second.id])
        #expect(model.copiedAccountID == second.id)
        #expect(pb.string(forType: .string)?.count == 8)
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

    @Test func rejectedExportAuthorizationLocksAndDropsCodes() async throws {
        let account = Account(issuer: "Example", name: "work")
        var first = true
        let model = AppModel(makeSession: {
            defer { first = false }
            let store = first ? TestStore([account]) : TestStore([account]) {
                if $0 == .read { throw KeychainError.locked }
            }
            return KeychainSession(context: TestContext(), store: store)
        })
        #expect(await model.unlock())
        model.surfaceDidAppear(isPanel: true)
        #expect(await model.loadCode(for: account) != nil)
        await #expect(throws: CancellationError.self) { try await model.makeGoogleExport(allowPartial: false) }
        #expect(model.lockState == .locked)
        #expect(model.cachedCode(for: account, at: .now) == nil)
        #expect(model.errorMessage == nil)
    }

    @Test func exportPreservesFreshMetadataReadErrors() async throws {
        let account = Account(issuer: "Example", name: "work")
        var first = true
        let model = AppModel(makeSession: {
            defer { first = false }
            let store = first ? TestStore([account]) : TestStore([account]) {
                if $0 == .load { throw KeychainError.status(errSecNotAvailable) }
            }
            return KeychainSession(context: TestContext(), store: store)
        })
        #expect(await model.unlock())
        defer { model.lock() }
        let failure = await #expect(throws: KeychainError.self) { try await model.makeGoogleExport(allowPartial: false) }
        guard case .status(errSecNotAvailable)? = failure else {
            Issue.record("Expected original Keychain error")
            return
        }
        #expect(model.errorMessage == nil)
        #expect(model.accountLoadState == .complete)
    }

    @Test(arguments: [true, false])
    func exportDuringFreshMetadataLoad(cancel: Bool) async throws {
        let account = Account(issuer: "Example", name: "work")
        let gate = StoreGate()
        gate.arm()
        var first = true
        let model = AppModel(makeSession: {
            defer { first = false }
            let store = first ? TestStore([account]) : TestStore([account]) {
                if $0 == .load { gate.pause() }
                if $0 == .read && cancel { Issue.record("Read a secret after cancellation") }
            }
            return KeychainSession(context: TestContext(), store: store)
        })
        #expect(await model.unlock())
        defer { model.lock() }
        let task = Task { try await model.makeGoogleExport(allowPartial: false) }
        try await gate.waitForCall()
        if cancel { task.cancel() } else { #expect(await model.reloadAccounts()) }
        gate.release()
        if cancel {
            await #expect(throws: CancellationError.self) { try await task.value }
        } else {
            var export = try await task.value
            #expect(export.codes.count == 1)
            export.wipe()
        }
        #expect(model.errorMessage == nil)
        #expect(model.isUnlocked)
    }

    @Test(arguments: [true, false])
    func changedExportRequiresReview(partial: Bool) async throws {
        let account = Account(issuer: "Example", name: "work")
        var first = true
        let model = AppModel(makeSession: {
            defer { first = false }
            let store = first ? TestStore([account]) : TestStore([], partial: partial)
            return KeychainSession(context: TestContext(), store: store)
        })
        #expect(await model.unlock())
        defer { model.lock() }
        if partial {
            await #expect(throws: KeychainError.self) { try await model.makeGoogleExport(allowPartial: false) }
            #expect(model.accountLoadState == .partial)
        } else {
            await #expect(throws: AppModel.ExportError.accountsChanged) { try await model.makeGoogleExport(allowPartial: false) }
        }
        #expect(model.accounts.isEmpty)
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

    @Test(arguments: [true, false])
    func keepOpenReopensAfterKeychainAuthorizationExpires(alreadyUnlocked: Bool) async throws {
        let account = Account(issuer: "Example", name: "work")
        let expired = Atomic(false)
        var prompts = 0
        let now = Mutex(ContinuousClock.now)
        let clock = Mutex(Date(timeIntervalSince1970: 1_800_000_017))
        let model = AppModel(now: { now.withLock { $0 } }, wallNow: { clock.withLock { $0 } }, makeSession: {
            prompts += 1
            let oldSession = alreadyUnlocked && prompts == 1
            return KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read && (oldSession || expired.load(ordering: .relaxed)) {
                    throw KeychainError.locked
                }
            })
        })
        defer { model.lock() }
        if alreadyUnlocked { #expect(await model.unlock()) }
        try #require(await model.startKeepOpen())
        let deadline = try #require(model.keepOpenUntil)
        model.surfaceDidAppear(isPanel: true)
        #expect(await model.loadCode(for: account) != nil)
        model.surfaceDidDisappear(isPanel: true)
        expired.store(true, ordering: .relaxed)
        now.withLock { $0 += .seconds(1800) }
        clock.withLock { $0.addTimeInterval(1800) }
        let date = clock.withLock { $0 }
        model.systemDidLock(.away)
        #expect(await model.unlock())
        model.surfaceDidAppear(isPanel: true)
        #expect(model.cachedCode(for: account, at: date) == nil)
        let expected = TOTP.code(secret: SensitiveBytes(bytes: [1, 2, 3]), at: date, parameters: account.parameters)
        #expect(await model.loadCode(for: account) == expected)
        #expect(model.isUnlocked)
        #expect(model.keepOpenUntil == deadline)
        #expect(prompts == (alreadyUnlocked ? 2 : 1))
        model.surfaceDidDisappear(isPanel: true)
        now.withLock { $0 += .seconds(KeepOpen.duration - 1800) }
        // The continuous deadline still applies if the wall clock moved back.
        model.systemDidLock(.away)
        #expect(!model.isUnlocked)
        #expect(model.keepOpenUntil == nil)
    }

    @Test func failedPreparationDoesNotEnableKeepOpen() async {
        let account = Account(issuer: "Example", name: "work")
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read { throw KeychainError.locked }
            })
        })
        #expect(await model.unlock())
        #expect(await !model.startKeepOpen())
        #expect(model.keepOpenUntil == nil)
        #expect(model.lockState == .locked)
        #expect(model.accounts.isEmpty)
    }

    @Test func lockDuringPreparationDiscardsCodes() async throws {
        let account = Account(issuer: "Example", name: "work")
        let gate = StoreGate()
        gate.arm()
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read { gate.pause() }
            })
        })
        let attempt = Task { await model.startKeepOpen() }
        try await gate.waitForCall()
        model.lock()
        gate.release()
        #expect(await !attempt.value)
        #expect(model.lockState == .locked)
        #expect(model.keepOpenUntil == nil)
        #expect(model.accounts.isEmpty)
        #expect(model.errorMessage == nil)
    }

    @Test func keepOpenIncludesNewAccountsAndDropsDeletedOnes() async throws {
        let expired = Atomic(false)
        let session = KeychainSession(context: TestContext(), store: TestStore {
            if $0 == .read && expired.load(ordering: .relaxed) { throw KeychainError.locked }
        })
        defer { session.invalidate() }
        try await session.authenticate(reason: "test")
        let start = Date.now
        _ = try await session.prepareKeepOpen(KeepOpenWindow())
        let candidate = ImportCandidate(issuer: "Example", name: "work", parameters: .standard,
                                        secret: SensitiveBytes(bytes: [1, 2, 3]))
        #expect(try await session.add([candidate]) == 1)
        let account = try #require(try await session.loadAccounts().accounts.first)
        expired.store(true, ordering: .relaxed)
        let later = start.addingTimeInterval(3600)
        let expected = TOTP.code(secret: SensitiveBytes(bytes: [1, 2, 3]), at: later, parameters: account.parameters)
        #expect(try await session.code(for: account, at: later) == expected)
        try await session.delete(account.id)
        await #expect(throws: KeychainError.self) { try await session.code(for: account, at: later) }
    }

    @Test func keepOpenRequiresRecentAuthenticationAndEndsOnUserSwitch() async {
        var count = 0
        let now = Mutex(ContinuousClock.now)
        let model = AppModel(now: { now.withLock { $0 } }, makeSession: {
            count += 1
            return KeychainSession(context: TestContext(), store: TestStore())
        })
        model.surfaceDidAppear(isPanel: true) // holds off the auto-lock
        #expect(await model.unlock())
        now.withLock { $0 += AppModel.authenticationGracePeriod }
        #expect(await model.startKeepOpen())
        #expect(count == 2)
        model.systemDidLock(.away)
        #expect(model.isUnlocked)
        #expect(model.keepOpenUntil != nil)
        model.systemDidLock(.userSwitch)
        #expect(!model.isUnlocked)
        #expect(model.keepOpenUntil == nil)
    }

    @Test func lockDuringKeepOpenDiscardsLatePromptError() async {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (responses, response) = AsyncStream.makeStream(of: Bool.self)
        var first = true
        let now = Mutex(ContinuousClock.now)
        let model = AppModel(now: { now.withLock { $0 } }, makeSession: {
            defer { first = false }
            let context = first ? TestContext() : TestContext {
                start.yield()
                var iterator = responses.makeAsyncIterator()
                return await iterator.next() ?? false
            }
            return KeychainSession(context: context, store: TestStore())
        })
        model.surfaceDidAppear(isPanel: true) // holds off the auto-lock
        #expect(await model.unlock())
        now.withLock { $0 += AppModel.authenticationGracePeriod }
        let attempt = Task { await model.startKeepOpen() }
        var events = started.makeAsyncIterator()
        await events.next()
        model.lock()
        response.yield(true)
        #expect(await !attempt.value)
        #expect(model.errorMessage == nil)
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
