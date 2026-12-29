import AuthBarCore
import Foundation
import LocalAuthentication
import Synchronization

/// The session owns this store exclusively. Tests can supply an in-memory store.
protocol AccountStorage {
    func loadAccounts(context: LAContext) throws -> KeychainStore.LoadResult
    func secret(for id: UUID, context: LAContext) throws -> SensitiveBytes
    func add(_ account: Account, secret: SensitiveBytes, context: LAContext) throws
    func update(_ account: Account, context: LAContext) throws
    func delete(id: UUID, context: LAContext) throws
}

/// A revocable Keychain session. Authentication contexts never cross
/// actor boundaries, and a slow Keychain call can't block the menu or Lock Now.
actor KeychainSession {
    private var context: LAContext
    private let makeContext: @Sendable () -> LAContext
    private var renewal: (id: UUID, context: LAContext)?
    private let store: any AccountStorage
    private var authenticated = false
    private(set) var hasUnloadedWrites = false
    private var window: KeepOpenWindow?
    private var exportDeadline: KeepOpenWindow?
    private var keptCodes: [UUID: KeepOpen.Codes] = [:]
    private let revoked = Atomic(false)

    init(context: sending LAContext = LAContext(), store: sending any AccountStorage = KeychainStore(),
         makeContext: @escaping @Sendable () -> LAContext = { LAContext() }) {
        self.makeContext = makeContext
        self.context = context
        self.store = store
    }

    func authenticate(reason: String, expiresWith window: KeepOpenWindow? = nil) async throws {
        exportDeadline = window
        try Task.checkCancellation()
        guard !revoked.load(ordering: .relaxed) else { throw KeychainError.locked }
        context.localizedCancelTitle = String(localized: "Cancel")
        do {
            try await withTaskCancellationHandler {
                guard try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) else {
                    throw LAError(.authenticationFailed)
                }
            } onCancel: { self.invalidate() }
        } catch let error as LAError where [.userCancel, .systemCancel, .appCancel].contains(error.code) {
            throw CancellationError()
        }
        context.interactionNotAllowed = true
        authenticated = true
        try checkAccess()
    }

    /// Revoke immediately, including between items in a running batch. The
    /// context itself is invalidated as soon as the current system call returns.
    nonisolated func invalidate() {
        revoked.store(true, ordering: .relaxed)
        Task { await invalidateContext() }
    }

    private func invalidateContext() {
        keptCodes.removeAll()
        renewal?.context.invalidate()
        context.invalidate()
    }

    private func checkAccess() throws {
        try Task.checkCancellation()
        guard authenticated, !revoked.load(ordering: .relaxed), window?.expired != true, exportDeadline?.expired != true else {
            throw KeychainError.locked
        }
    }

    /// During keep-open, only an explicit management operation may renew
    /// Keychain access. Retry one rejected operation, never a whole write batch.
    private func manage<T>(allowRenewal: Bool = true, _ operation: () throws -> T) async throws -> T {
        try checkAccess()
        do {
            return try operation()
        } catch KeychainError.locked where window != nil {
            try checkAccess()
            guard allowRenewal, renewal == nil else { throw KeychainError.authorizationRequired }
            let fresh = makeContext()
            let id = UUID()
            renewal = (id, fresh)
            defer {
                renewal = nil
                if context !== fresh { fresh.invalidate() }
            }
            fresh.localizedCancelTitle = String(localized: "Cancel")
            do {
                let success = try await withTaskCancellationHandler {
                    try await fresh.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: AuthReason.manage)
                } onCancel: { Task { await self.cancelRenewal(id) } }
                guard success else { throw KeychainError.authorizationRequired }
            } catch {
                try checkAccess()
                throw KeychainError.authorizationRequired
            }
            try checkAccess()
            fresh.interactionNotAllowed = true
            context.invalidate()
            context = fresh
            do { return try operation() }
            catch KeychainError.locked {
                try checkAccess()
                throw KeychainError.authorizationRequired
            }
        }
    }

    private func cancelRenewal(_ id: UUID) {
        if renewal?.id == id { renewal?.context.invalidate() }
    }

    private func readAccounts() throws -> KeychainStore.LoadResult {
        try checkAccess()
        var result = try store.loadAccounts(context: context)
        result.accounts = AccountList.sorted(result.accounts)
        return result
    }

    func loadAccounts(allowRenewal: Bool = true) async throws -> KeychainStore.LoadResult {
        try await manage(allowRenewal: allowRenewal) {
            let result = try readAccounts()
            if let window { try prepare(result.accounts, in: window) }
            hasUnloadedWrites = false
            return result
        }
    }

    /// The window and sealed codes in use before `prepareKeepOpen` replaced them.
    struct KeepOpenState: Sendable {
        fileprivate let window: KeepOpenWindow?
        fileprivate let codes: [UUID: KeepOpen.Codes]
    }

    /// Starts or replaces the keep-open window. This may be the session already
    /// in use, so a failure leaves its earlier window and codes as they were. If
    /// the caller drops the result, it has to put `previous` back itself.
    func prepareKeepOpen(_ window: KeepOpenWindow) throws -> (result: KeychainStore.LoadResult, previous: KeepOpenState) {
        let previous = KeepOpenState(window: self.window, codes: keptCodes)
        self.window = window
        keptCodes = [:] // codes prepared for an earlier window end too soon
        do {
            let result = try readAccounts()
            try prepare(result.accounts, in: window)
            return (result, previous)
        } catch {
            restoreKeepOpen(previous)
            throw error
        }
    }

    func restoreKeepOpen(_ state: KeepOpenState) {
        guard !revoked.load(ordering: .relaxed) else { return } // its codes are gone for good
        window = state.window
        keptCodes = state.codes
    }

    /// Build the complete replacement before publishing it. A metadata retry
    /// can introduce new accounts or remove ones no longer in the Keychain.
    private func prepare(_ accounts: [Account], in window: KeepOpenWindow) throws {
        var prepared: [UUID: KeepOpen.Codes] = [:]
        for account in accounts {
            try checkAccess()
            if let codes = keptCodes[account.id], codes.parameters == account.parameters {
                prepared[account.id] = codes
                continue
            }
            let secret = try store.secret(for: account.id, context: context)
            defer { secret.wipe() }
            prepared[account.id] = try prepareCodes(for: account, secret: secret, in: window)
        }
        try checkAccess()
        keptCodes = prepared
    }

    private func prepareCodes(for account: Account, secret: SensitiveBytes,
                              in window: KeepOpenWindow) throws -> KeepOpen.Codes {
        try checkAccess()
        let start = max(window.start, window.wallNow())
        guard start < window.end else { throw KeychainError.locked }
        guard let codes = try KeepOpen.Codes(secret: secret, parameters: account.parameters, from: start,
                                             until: window.end, checkAccess: checkAccess) else {
            throw KeychainError.corruptItem
        }
        return codes
    }

    func code(for account: Account, at date: Date) throws -> String {
        try checkAccess()
        if let window {
            guard date < window.end else { throw KeychainError.locked }
            guard let codes = keptCodes[account.id], codes.parameters == account.parameters,
                  let code = try codes.code(at: date) else { throw KeychainError.codeUnavailable }
            try checkAccess()
            return code
        }
        let secret = try store.secret(for: account.id, context: context)
        defer { secret.wipe() }
        try checkAccess()
        return TOTP.code(secret: secret, at: date, parameters: account.parameters)
    }

    func update(_ changed: [Account]) async throws {
        let original = context
        for account in changed {
            try await manage(allowRenewal: original === context) { try store.update(account, context: context) }
            hasUnloadedWrites = true
        }
    }

    func delete(_ id: UUID) async throws {
        try await manage { try store.delete(id: id, context: context) }
        hasUnloadedWrites = true
        keptCodes[id] = nil
    }

    func duplicates(_ candidates: [ImportCandidate], in accounts: [Account]) async throws -> Set<UUID> {
        try await manage { try findDuplicates(candidates, in: accounts) }
    }

    private func findDuplicates(_ candidates: [ImportCandidate], in accounts: [Account]) throws -> Set<UUID> {
        try checkAccess()
        return try ImportIndex.duplicates(candidates, in: accounts) { id in
            try checkAccess()
            return try store.secret(for: id, context: context)
        }
    }

    /// Recheck against the Keychain at save time. A previous attempt may have
    /// stopped partway through, or the user may have edited another window.
    func add(_ candidates: [ImportCandidate]) async throws -> Int {
        let original = context
        let (accounts, existing) = try await manage {
            let accounts = try readAccounts().accounts
            return (accounts, try findDuplicates(candidates, in: accounts))
        }
        let pending = candidates.filter { !existing.contains($0.id) }
        let imported = AccountList.imported(pending, after: accounts)
        for (account, candidate) in zip(imported, pending) {
            try checkAccess()
            // Prepare before the write so cancellation can't leave a saved
            // account without codes for the rest of the window.
            let codes = try window.map { try prepareCodes(for: account, secret: candidate.secret, in: $0) }
            try await manage(allowRenewal: original === context) {
                try store.add(account, secret: candidate.secret, context: context)
            }
            hasUnloadedWrites = true
            keptCodes[account.id] = codes
        }
        candidates.forEach { $0.secret.wipe() }
        return imported.count
    }

    /// Only the encoded output crosses back to the UI.
    func export<Result: Sendable>(_ accounts: [Account],
                                  encode: @Sendable ([ExportEntry]) throws -> Result) throws -> Result {
        var entries: [ExportEntry] = []
        defer { entries.forEach { $0.secret.wipe() } }
        for account in accounts {
            try checkAccess()
            entries.append(ExportEntry(account: account, secret: try store.secret(for: account.id, context: context)))
        }
        try checkAccess()
        return try encode(entries)
    }
}
