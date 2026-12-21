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

/// One authentication and its Keychain operations. The context never crosses
/// actor boundaries, and a slow Keychain call can't block the menu or Lock Now.
actor KeychainSession {
    private let context: LAContext
    private let store: any AccountStorage
    private var authenticated = false
    private let revoked = Atomic(false)

    init(context: sending LAContext = LAContext(), store: sending any AccountStorage = KeychainStore()) {
        self.context = context
        self.store = store
    }

    func authenticate(reason: String) async throws {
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

    private func invalidateContext() { context.invalidate() }

    private func checkAccess() throws {
        try Task.checkCancellation()
        guard authenticated, !revoked.load(ordering: .relaxed) else { throw KeychainError.locked }
    }

    func loadAccounts() throws -> KeychainStore.LoadResult {
        try checkAccess()
        var result = try store.loadAccounts(context: context)
        result.accounts = AccountList.sorted(result.accounts)
        return result
    }

    func code(for account: Account, counter: UInt64) throws -> String {
        try checkAccess()
        let secret = try store.secret(for: account.id, context: context)
        defer { secret.wipe() }
        try checkAccess()
        return TOTP.code(secret: secret, counter: counter, parameters: account.parameters)
    }

    func update(_ changed: [Account]) throws {
        for account in changed {
            try checkAccess()
            try store.update(account, context: context)
        }
    }

    func delete(_ id: UUID) throws {
        try checkAccess()
        try store.delete(id: id, context: context)
    }

    func duplicates(_ candidates: [ImportCandidate], in accounts: [Account]) throws -> Set<UUID> {
        try checkAccess()
        return try ImportIndex.duplicates(candidates, in: accounts) { id in
            try checkAccess()
            return try store.secret(for: id, context: context)
        }
    }

    /// Recheck against the Keychain at save time. A previous attempt may have
    /// stopped partway through, or the user may have edited another window.
    func add(_ candidates: [ImportCandidate]) throws -> Int {
        let accounts = try loadAccounts().accounts
        let existing = try duplicates(candidates, in: accounts)
        let pending = candidates.filter { !existing.contains($0.id) }
        let imported = AccountList.imported(pending, after: accounts)
        for (account, candidate) in zip(imported, pending) {
            try checkAccess()
            try store.add(account, secret: candidate.secret, context: context)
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
