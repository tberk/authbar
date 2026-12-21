import AppKit
import AuthBarCore
import LocalAuthentication
import Observation
import os

private let log = Logger(subsystem: "AuthBar", category: "app")

/// Central state. Secrets are never stored here: they are fetched from the
/// Keychain for a single code computation and wiped immediately.
/// Why AuthBar asks for Touch ID or the Mac password. macOS puts each one into
/// its own sentence: "AuthBar is trying to unlock your authenticator codes."
enum AuthReason {
    static var unlock: String {
        String(localized: "unlock your authenticator codes",
               comment: "Ends the system's Touch ID prompt, which starts “AuthBar is trying to”. Lowercase, no full stop.")
    }

    static var keepOpen: String {
        String(localized: "keep AuthBar open for 24 hours",
               comment: "Ends the system's Touch ID prompt, which starts “AuthBar is trying to”. Lowercase, no full stop.")
    }

    static var export: String {
        String(localized: "export your authenticator accounts",
               comment: "Ends the system's Touch ID prompt, which starts “AuthBar is trying to”. Lowercase, no full stop.")
    }
}

@MainActor
@Observable
final class AppModel {
    enum LockState: Equatable { case locked, unlocking, unlocked }

    enum AccountLoadState {
        case complete, partial, failed

        func permitsExport(allowPartial: Bool) -> Bool {
            self == .complete || (self == .partial && allowPartial)
        }
    }

    private(set) var lockState: LockState = .locked
    private(set) var accounts: [Account] = []
    private(set) var accountLoadState: AccountLoadState = .complete
    var searchText = ""
    var errorMessage: String?
    /// Bumped each time the panel opens so the view can refocus search.
    private(set) var panelOpenCount = 0
    /// True while the menu bar panel is on screen; decorative animation runs only then.
    private(set) var isPanelVisible = false
    private(set) var copiedAccountID: UUID?
    /// Set while "keep open for 24 hours" is running: the auto-lock countdown is
    /// paused until then, and sleep and screen lock don't lock. Never stored, so
    /// quitting ends it, and so does any lock.
    private(set) var keepOpenUntil: Date?

    let settings = AppSettings()
    @ObservationIgnored let clipboard = Clipboard()
    @ObservationIgnored private let store = KeychainStore()
    @ObservationIgnored private var context: LAContext?
    @ObservationIgnored private var lockTask: Task<Void, Never>?
    @ObservationIgnored private var keepOpenTask: Task<Void, Never>?
    @ObservationIgnored private var activeSurfaces = 0
    /// Bumped by every `lock()`, so an unlock prompt that was already up when
    /// the app locked can't unlock it once it finishes.
    @ObservationIgnored private var lockGeneration = 0
    /// One code per account for the current window; not secret material,
    /// but still dropped on lock and when the panel closes.
    @ObservationIgnored private var codeCache: [UUID: (counter: UInt64, code: String)] = [:]
    @ObservationIgnored var onLock: (() -> Void)?

    #if DEBUG
    /// Screenshot mode only: in-memory demo secrets and a row drawn as hovered.
    @ObservationIgnored private var demoSecrets: [UUID: Data] = [:]
    var demoHoveredID: UUID?

    func enterDemoMode(accounts: [(Account, secret: Data)]) {
        demoSecrets = Dictionary(uniqueKeysWithValues: accounts.map { ($0.0.id, $0.secret) })
        self.accounts = AccountList.sorted(accounts.map(\.0))
        lockState = .unlocked
    }

    func setDemoState(searchText: String = "", copiedAccountID: UUID? = nil) {
        self.searchText = searchText
        self.copiedAccountID = copiedAccountID
    }
    #endif

    var isUnlocked: Bool { lockState == .unlocked }
    var isSearching: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }
    var visibleAccounts: [Account] { AccountList.filter(accounts, query: searchText) }

    // MARK: - Locking

    /// Asks for Touch ID (or the Mac password) if locked. Returns true if unlocked.
    func unlock(reason: String = AuthReason.unlock) async -> Bool {
        if lockState == .unlocked { return true }
        guard lockState == .locked else { return false }
        lockState = .unlocking
        let generation = lockGeneration

        let ctx = LAContext()
        ctx.localizedCancelTitle = String(localized: "Cancel")
        do {
            try await Self.evaluate(ctx, reason: reason)
        } catch {
            // Locked meanwhile: the state belongs to `lock()` or a newer attempt.
            guard generation == lockGeneration else { return false }
            lockState = .locked
            if let la = error as? LAError, [.userCancel, .systemCancel, .appCancel].contains(la.code) { return false }
            errorMessage = error.localizedDescription
            return false
        }
        // The app locked while the prompt was up (sleep, screen lock, Lock Now):
        // that lock wins, and this authentication is thrown away.
        guard generation == lockGeneration else {
            ctx.invalidate()
            return false
        }
        // From here on the keychain must never show its own prompt.
        ctx.interactionNotAllowed = true
        context = ctx
        lockState = .unlocked
        reloadAccounts()
        armLockTimerIfIdle()
        return true
    }

    private nonisolated static func evaluate(_ ctx: LAContext, reason: String) async throws {
        let box = UncheckedBox(ctx)
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            box.value.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, error in
                if ok { cont.resume() } else { cont.resume(throwing: error ?? LAError(.authenticationFailed)) }
            }
        }
    }

    func lock() {
        guard lockState != .locked else { return }
        lockGeneration += 1
        lockTask?.cancel()
        lockTask = nil
        keepOpenTask?.cancel()
        keepOpenTask = nil
        keepOpenUntil = nil
        context?.invalidate()
        context = nil
        codeCache.removeAll()
        accounts = []
        accountLoadState = .complete
        searchText = ""
        copiedAccountID = nil
        lockState = .locked
        onLock?()
        log.info("Locked")
    }

    /// Call when the panel or a window that shows secrets (Add Account, Export)
    /// becomes visible / goes away. The auto-lock countdown runs only while none
    /// of them is on screen; the Settings window doesn't count.
    func surfaceDidAppear(isPanel: Bool = false) {
        activeSurfaces += 1
        if isPanel { panelOpenCount += 1; isPanelVisible = true }
        lockTask?.cancel()
        lockTask = nil
    }

    func surfaceDidDisappear(isPanel: Bool = false) {
        activeSurfaces = max(0, activeSurfaces - 1)
        if isPanel {
            isPanelVisible = false
            codeCache.removeAll()
            searchText = ""
            copiedAccountID = nil
        }
        armLockTimerIfIdle()
    }

    private func armLockTimerIfIdle() {
        guard isUnlocked, activeSurfaces == 0, keepOpenUntil == nil else { return }
        lockTask?.cancel()
        let timeout = settings.lockTimeout
        // A single one-shot sleep: no repeating timer while idle.
        lockTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timeout))
            guard !Task.isCancelled else { return }
            self?.lock()
        }
    }

    // MARK: - Keep open

    /// Keeps AuthBar unlocked for 24 hours instead of the usual timeout. Always
    /// asks for Touch ID (or the Mac password) first, even while unlocked, so
    /// nobody can switch it on at a Mac that was left open for a moment.
    /// It runs through sleep and screen lock; a user switch and Lock Now still
    /// lock, and end it.
    /// Returns false if authentication was cancelled or failed.
    @discardableResult
    func startKeepOpen() async -> Bool {
        let reason = AuthReason.keepOpen
        if isUnlocked {
            let generation = lockGeneration
            let ctx = LAContext()
            ctx.localizedCancelTitle = String(localized: "Cancel")
            defer { ctx.invalidate() }
            do {
                try await Self.evaluate(ctx, reason: reason)
            } catch {
                if let la = error as? LAError, [.userCancel, .systemCancel, .appCancel].contains(la.code) { return false }
                errorMessage = error.localizedDescription
                return false
            }
            // The app may have locked while the prompt was up.
            guard generation == lockGeneration, isUnlocked else { return false }
        } else {
            guard await unlock(reason: reason) else { return false }
        }
        lockTask?.cancel()
        lockTask = nil
        keepOpenTask?.cancel()
        keepOpenUntil = Date.now.addingTimeInterval(KeepOpen.duration)
        // The continuous clock keeps running through sleep, so this fires on
        // wake if the deadline passed meanwhile.
        keepOpenTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(KeepOpen.duration))
            guard !Task.isCancelled else { return }
            self?.lock()
        }
        log.info("Keeping open for 24 hours")
        return true
    }

    /// Sleep, screen lock and user switching lock right away. While keeping
    /// open, only a user switch does: the rest leave the 24 hours running.
    func systemDidLock(_ event: SystemLockObserver.Event) {
        if event == .away, let keepOpenUntil, keepOpenUntil > .now { return }
        lock()
    }

    // MARK: - Codes

    func code(for account: Account, at date: Date) -> String? {
        #if DEBUG
        if let demo = demoSecrets[account.id] {
            return TOTP.code(secret: SensitiveBytes(bytes: demo), at: date, parameters: account.parameters)
        }
        #endif
        guard let context, isUnlocked else { return nil }
        let counter = TOTP.counter(at: date, period: account.parameters.period)
        if let cached = codeCache[account.id], cached.counter == counter { return cached.code }
        do {
            let secret = try store.secret(for: account.id, context: context)
            defer { secret.wipe() }
            let code = TOTP.code(secret: secret, counter: counter, parameters: account.parameters)
            codeCache[account.id] = (counter, code)
            return code
        } catch KeychainError.locked {
            lock()
            return nil
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    func copyCode(for account: Account) -> Bool {
        guard let code = code(for: account, at: .now) else { return false }
        clipboard.copy(code)
        copiedAccountID = account.id
        return true
    }

    // MARK: - Account management

    func reloadAccounts() {
        guard let context else { return }
        do {
            let result = try store.loadAccounts(context: context)
            accounts = AccountList.sorted(result.accounts)
            accountLoadState = result.hasUnreadableItems ? .partial : .complete
        } catch {
            accountLoadState = .failed
            errorMessage = error.localizedDescription
        }
    }

    func rename(_ account: Account, issuer: String, name: String) {
        var updated = account
        updated.issuer = issuer.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !(updated.issuer.isEmpty && updated.name.isEmpty) else { return }
        save([updated])
    }

    func togglePin(_ account: Account) {
        save([AccountList.togglingPin(account, in: accounts)])
    }

    func move(pinned: Bool, from source: IndexSet, to destination: Int) {
        save(AccountList.move(in: accounts, pinned: pinned, from: source, to: destination))
    }

    /// Moves an account to another's place in the same section (tile drag and drop).
    func move(_ id: UUID, onto targetID: UUID) {
        save(AccountList.move(in: accounts, id: id, onto: targetID))
    }

    func delete(_ account: Account) {
        guard let context else { return }
        do {
            try store.delete(id: account.id, context: context)
            codeCache[account.id] = nil
            accounts.removeAll { $0.id == account.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save(_ changed: [Account]) {
        guard let context, !changed.isEmpty else { return }
        do {
            for account in changed { try store.update(account, context: context) }
            var byID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
            for account in changed { byID[account.id] = account }
            accounts = AccountList.sorted(Array(byID.values))
        } catch {
            errorMessage = error.localizedDescription
            reloadAccounts()
        }
    }

    // MARK: - Importing

    /// IDs of candidates that already exist (same label, code settings and secret).
    func existingDuplicates(among candidates: [ImportCandidate]) -> Set<UUID> {
        guard let context else { return [] }
        var duplicates = Set<UUID>()
        for candidate in candidates {
            for existing in accounts {
                guard candidate.matches(issuer: existing.issuer, name: existing.name,
                                        parameters: existing.parameters) else { continue }
                guard let secret = try? store.secret(for: existing.id, context: context) else { continue }
                defer { secret.wipe() }
                if secret.isEqual(to: candidate.secret) { duplicates.insert(candidate.id); break }
            }
        }
        return duplicates
    }

    struct ImportResult { var added = 0; var skipped = 0 }

    /// Saves candidates, skipping ones that already exist, and wipes their
    /// secrets once all are saved. If it throws, the secrets are left intact so
    /// the caller can retry: accounts saved before the failure are then skipped
    /// as duplicates. A candidate wipes itself when it is released.
    func importAccounts(_ candidates: [ImportCandidate]) throws -> ImportResult {
        guard let context else { throw KeychainError.locked }
        let duplicates = existingDuplicates(among: candidates)
        let pending = candidates.filter { !duplicates.contains($0.id) }
        let imported = AccountList.imported(pending, after: accounts)
        do {
            for (account, candidate) in zip(imported, pending) {
                try store.add(account, secret: candidate.secret, context: context)
            }
        } catch {
            // Show what did get saved, and let a retry see it as existing.
            reloadAccounts()
            throw error
        }
        candidates.forEach { $0.secret.wipe() }
        reloadAccounts()
        return ImportResult(added: imported.count, skipped: candidates.count - imported.count)
    }

    // MARK: - Exporting

    /// Asks for Touch ID / the password again, even while unlocked, and reads
    /// every secret through that fresh context. Returns nil if the user cancels.
    /// The caller must wipe every returned secret.
    private func authorizedExportEntries(allowPartial: Bool) async throws -> [ExportEntry]? {
        guard isUnlocked else { throw KeychainError.locked }
        guard !accounts.isEmpty, accountLoadState.permitsExport(allowPartial: allowPartial) else {
            throw KeychainError.corruptItem
        }
        let generation = lockGeneration
        let ctx = LAContext()
        ctx.localizedCancelTitle = String(localized: "Cancel")
        do {
            try await Self.evaluate(ctx, reason: AuthReason.export)
        } catch {
            if let la = error as? LAError, [.userCancel, .systemCancel, .appCancel].contains(la.code) { return nil }
            throw error
        }
        ctx.interactionNotAllowed = true
        defer { ctx.invalidate() }
        // The app may have locked while the prompt was up.
        guard generation == lockGeneration, isUnlocked else { throw KeychainError.locked }
        // Recheck after authentication in case a previously readable item is now missing metadata.
        reloadAccounts()
        guard !accounts.isEmpty, accountLoadState.permitsExport(allowPartial: allowPartial) else {
            throw KeychainError.corruptItem
        }

        var entries: [ExportEntry] = []
        do {
            for account in accounts {
                entries.append(ExportEntry(account: account, secret: try store.secret(for: account.id, context: ctx)))
            }
        } catch {
            entries.forEach { $0.secret.wipe() }
            throw error
        }
        log.info("Exported \(entries.count, privacy: .public) accounts")
        return entries
    }

    /// Encrypted backup file contents, or nil if the user cancelled authentication.
    func makeBackup(passphrase: String, allowPartial: Bool) async throws -> Data? {
        // Check before prompting, so a bad passphrase doesn't cost a Touch ID.
        guard passphrase.count >= Backup.minimumPassphraseLength else { throw Backup.Error.passphraseTooShort }
        guard let entries = try await authorizedExportEntries(allowPartial: allowPartial) else { return nil }
        defer { entries.forEach { $0.secret.wipe() } }
        return try await Task.detached(priority: .userInitiated) {
            try Backup.encrypt(entries, passphrase: passphrase)
        }.value
    }

    /// Google Authenticator transfer QR payloads, or nil if the user cancelled authentication.
    func makeGoogleExport(allowPartial: Bool) async throws -> GoogleMigration.Export? {
        guard let entries = try await authorizedExportEntries(allowPartial: allowPartial) else { return nil }
        defer { entries.forEach { $0.secret.wipe() } }
        return try GoogleMigration.export(entries)
    }
}

/// Moves a non-Sendable reference across the callback boundary; the value is
/// only touched by the single LocalAuthentication call that owns it.
private struct UncheckedBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}
