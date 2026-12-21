import AuthBarCore
import Foundation
import LocalAuthentication
import Synchronization
import Testing
@testable import AuthBar

@MainActor
struct KeepOpenSessionTests {
    private let account = Account(issuer: "Example", name: "work")

    private func candidate(_ name: String = "home") -> ImportCandidate {
        ImportCandidate(issuer: "Example", name: name, parameters: .standard, secret: SensitiveBytes(bytes: [1, 2, 3]))
    }

    @Test func backwardCorrectionNeverFallsBackToKeychain() async throws {
        let start = Date(timeIntervalSince1970: 1_800_000_017)
        let clock = Mutex(start)
        let model = AppModel(wallNow: { clock.withLock { $0 } }, makeSession: {
            KeychainSession(context: TestContext(), store: TestStore {
                if $0 == .read { Issue.record("Unexpected secret read") }
            })
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        clock.withLock { $0.addTimeInterval(-5) }
        #expect(try await model.importAccounts([candidate()]).added == 1)
        let saved = try #require(model.accounts.first)
        model.surfaceDidAppear(isPanel: true)
        let expected = TOTP.code(secret: SensitiveBytes(bytes: [1, 2, 3]), at: start, parameters: .standard)
        #expect(await model.loadCode(for: saved) == expected)
        clock.withLock { $0.addTimeInterval(-30) }
        #expect(await model.loadCode(for: saved) == nil)
        #expect(model.errorMessage != nil)
        #expect(model.isUnlocked)
        clock.withLock { $0.addTimeInterval(3600) }
        #expect(await model.loadCode(for: saved) != nil)
    }

    enum Action: CaseIterable { case edit, reload, duplicateCheck, add, export, wake, open, start }

    @Test(arguments: Action.allCases)
    func wallDeadlineClosesAllEntryPoints(_ action: Action) async throws {
        let clock = Mutex(Date.now)
        let expired = Atomic(false)
        let model = AppModel(wallNow: { clock.withLock { $0 } }, makeSession: {
            KeychainSession(context: TestContext { !expired.load(ordering: .relaxed) }, store: TestStore([account]) { _ in
                if expired.load(ordering: .relaxed) { Issue.record("Store call past expiry") }
            })
        })
        try #require(await model.startKeepOpen())
        expired.store(true, ordering: .relaxed)
        clock.withLock { $0.addTimeInterval(KeepOpen.duration) }
        switch action {
        case .edit: model.delete(account)
        case .reload: #expect(await !model.reloadAccounts())
        case .duplicateCheck:
            await #expect(throws: KeychainError.self) { try await model.existingDuplicates(among: [candidate()]) }
        case .add:
            await #expect(throws: KeychainError.self) { try await model.importAccounts([candidate()]) }
        case .export:
            await #expect(throws: KeychainError.self) { try await model.makeGoogleExport(allowPartial: false) }
        case .wake: model.systemDidLock(.checkDeadline)
        case .open: #expect(await !model.unlock())
        case .start: #expect(await !model.startKeepOpen())
        }
        #expect(model.lockState == .locked)
        #expect(model.keepOpenUntil == nil)
        #expect(model.accounts.isEmpty)
    }

    @Test func deadlineWhileImportIsReadingPreventsWrite() async throws {
        let clock = Mutex(Date.now)
        let expireOnLoad = Atomic(false)
        let session = KeychainSession(context: TestContext(), store: TestStore {
            if $0 == .load, expireOnLoad.load(ordering: .relaxed) {
                clock.withLock { $0.addTimeInterval(KeepOpen.duration) }
            }
            if $0 == .add { Issue.record("Saved after expiry") }
        })
        defer { session.invalidate() }
        try await session.authenticate(reason: "test")
        _ = try await session.prepareKeepOpen(KeepOpenWindow(wallNow: { clock.withLock { $0 } }))
        expireOnLoad.store(true, ordering: .relaxed)
        await #expect(throws: KeychainError.self) { try await session.add([candidate()]) }
    }

    @Test(arguments: TestStore.Operation.allCases)
    func managementRenewsOnlyRejectedAccess(_ operation: TestStore.Operation) async throws {
        let expired = Atomic(false)
        let prompts = Mutex(0)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == operation, expired.load(ordering: .relaxed) { throw KeychainError.locked }
            }, makeContext: {
                TestContext {
                    prompts.withLock { $0 += 1 }
                    expired.store(false, ordering: .relaxed)
                    return true
                }
            })
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        let deadline = model.keepOpenUntil
        expired.store(true, ordering: .relaxed)
        switch operation {
        case .load: #expect(await model.reloadAccounts())
        case .read:
            let duplicate = candidate("work")
            #expect(try await model.existingDuplicates(among: [duplicate]) == [duplicate.id])
        case .add: #expect(try await model.importAccounts([candidate()]).added == 1)
        case .update: model.togglePin(account)
        case .delete: model.delete(account)
        }
        for _ in 0..<100 where model.isEditingAccounts { try await Task.sleep(for: .milliseconds(10)) }
        #expect(prompts.withLock { $0 } == 1)
        #expect(model.isUnlocked)
        #expect(model.keepOpenUntil == deadline)
        if operation == .delete { #expect(model.accounts.isEmpty) }
        if operation == .update { #expect(model.accounts.first?.isPinned == true) }
    }

    @Test(arguments: [true, false])
    func deniedRenewalPreservesPreparedCodes(cancel: Bool) async throws {
        let expired = Atomic(false)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read && expired.load(ordering: .relaxed) { throw KeychainError.locked }
            }, makeContext: { TestContext {
                if cancel { throw LAError(.userCancel) }
                return true
            } })
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        expired.store(true, ordering: .relaxed)
        await #expect(throws: KeychainError.self) { try await model.existingDuplicates(among: [candidate("work")]) }
        model.surfaceDidAppear(isPanel: true)
        #expect(await model.loadCode(for: account) != nil)
        #expect(model.isUnlocked)
    }

    @Test(arguments: [true, false])
    func preparationExcludesMutationsAndPreservesIdleTime(cancel: Bool) async throws {
        let gate = StoreGate()
        let clock = Mutex(ContinuousClock.now)
        var attempts = 0
        let model = AppModel(now: { clock.withLock { $0 } }, makeSession: {
            attempts += 1
            return KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .read { gate.pause() }
                if $0 == .delete || $0 == .add { Issue.record("Write during preparation") }
            })
        })
        defer { model.lock() }
        try #require(await model.unlock())
        gate.arm()
        let setup = Task { await model.startKeepOpen() }
        try await gate.waitForCall()
        #expect(await !model.startKeepOpen())
        #expect(attempts == 2)
        model.delete(account)
        await #expect(throws: AppModel.AccountError.self) { try await model.importAccounts([candidate()]) }
        clock.withLock { $0 += .seconds(301) }
        model.settings.onLockTimeoutChange?()
        #expect(model.isUnlocked)
        if cancel { setup.cancel() }
        gate.release()
        #expect(await setup.value == !cancel)
        #expect(model.isUnlocked == !cancel)
        #expect(!model.isEditingAccounts)
    }

    @Test func deniedImportDoesNotPromptAgainOnRefresh() async throws {
        let expired = Atomic(false)
        let prompts = Mutex(0)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) { _ in
                if expired.load(ordering: .relaxed) { throw KeychainError.locked }
            }, makeContext: { TestContext {
                prompts.withLock { $0 += 1 }
                throw LAError(.userCancel)
            } })
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        expired.store(true, ordering: .relaxed)
        await #expect(throws: KeychainError.self) { try await model.importAccounts([candidate()]) }
        #expect(prompts.withLock { $0 } == 1)
        #expect(model.isUnlocked)
        #expect(!model.isEditingAccounts)
        #expect(model.accountLoadState == .complete)
        #expect(model.errorMessage == nil)
        model.delete(account)
        for _ in 0..<100 where model.isEditingAccounts { try await Task.sleep(for: .milliseconds(10)) }
        #expect(prompts.withLock { $0 } == 2)
        #expect(model.accountLoadState == .complete)
        #expect(model.accounts == [account])
    }

    @Test func failedRefreshAfterCommittedWriteStillRequiresRetry() async throws {
        let written = Atomic(false)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .add { written.store(true, ordering: .relaxed) }
                if $0 == .load && written.load(ordering: .relaxed) { throw KeychainError.locked }
            }, makeContext: { TestContext {
                Issue.record("Background refresh prompted for authentication")
                return false
            } })
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        #expect(try await model.importAccounts([candidate()]).added == 1)
        #expect(model.accountLoadState == .failed)
        #expect(model.isUnlocked)
    }

    @Test func largeLibraryReopensWithoutMoreKeychainReads() async throws {
        let accounts = (0..<100).map { Account(issuer: "Example", name: String($0)) }
        let reads = Mutex(0)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore(accounts) {
                if $0 == .read { reads.withLock { $0 += 1 } }
            })
        })
        defer { model.lock() }
        try #require(await model.startKeepOpen())
        for _ in 0..<2 {
            model.surfaceDidAppear(isPanel: true)
            for account in accounts { #expect(await model.loadCode(for: account) != nil) }
            model.surfaceDidDisappear(isPanel: true)
        }
        #expect(reads.withLock { $0 } == accounts.count)
    }

    @Test func lockDuringRenewalPreventsRetry() async throws {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let (response, reply) = AsyncStream.makeStream(of: Bool.self)
        let writes = Mutex(0)
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account]) {
                if $0 == .delete {
                    writes.withLock { $0 += 1 }
                    throw KeychainError.locked
                }
            }, makeContext: { TestContext {
                start.yield()
                var iterator = response.makeAsyncIterator()
                return await iterator.next() ?? false
            } })
        })
        try #require(await model.startKeepOpen())
        model.delete(account)
        var events = started.makeAsyncIterator()
        await events.next()
        model.lock()
        reply.yield(true)
        try await Task.sleep(for: .milliseconds(50))
        #expect(writes.withLock { $0 } == 1)
        #expect(model.lockState == .locked)
        #expect(model.accounts.isEmpty)
    }

    @Test func incompletePreparationLeavesPreviousSessionIntact() async throws {
        let reads = Mutex(0)
        let other = Account(issuer: "Example", name: "two")
        let model = AppModel(makeSession: {
            KeychainSession(context: TestContext(), store: TestStore([account, other]) {
                if $0 == .read, reads.withLock({ $0 += 1; return $0 }) == 2 { throw KeychainError.corruptItem }
            })
        })
        defer { model.lock() }
        try #require(await model.unlock())
        #expect(await !model.startKeepOpen())
        #expect(model.keepOpenError == KeychainError.corruptItem.localizedDescription)
        #expect(model.errorMessage == nil)
        #expect(model.keepOpenUntil == nil)
        model.surfaceDidAppear(isPanel: true)
        #expect(await model.loadCode(for: account) != nil)
    }
}
