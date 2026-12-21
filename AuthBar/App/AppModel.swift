import AppKit
import AuthBarCore
import Observation
import os

private let log = Logger(subsystem: "AuthBar", category: "app")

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

/// Central state. Secrets are fetched from the Keychain for one operation at a time.
@MainActor
@Observable
final class AppModel {
    enum LockState: Equatable { case locked, unlocking, unlocked }

    enum ExportError: LocalizedError {
        case accountsChanged

        var errorDescription: String? {
            String(localized: "The account list changed. Review it and try exporting again.")
        }
    }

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

    let settings: AppSettings
    private let now: () -> ContinuousClock.Instant
    @ObservationIgnored private var idleSince: ContinuousClock.Instant?

    private let makeSession: () -> KeychainSession
    let clipboard: Clipboard
    @ObservationIgnored private var session: KeychainSession?
    @ObservationIgnored private var temporarySessions: [UUID: KeychainSession] = [:]
    @ObservationIgnored private var loadRequest = 0
    @ObservationIgnored private var copyTask: Task<Void, Never>?
    private(set) var isEditingAccounts = false
    @ObservationIgnored private var lockTask: Task<Void, Never>?
    @ObservationIgnored private var keepOpenTask: Task<Void, Never>?
    @ObservationIgnored private var activeSurfaces = 0
    /// One code per account for the current window; not secret material,
    /// but still dropped on lock and when the panel closes.
    private var codeCache: [UUID: (counter: UInt64, code: String)] = [:]
    @ObservationIgnored var onLock: (() -> Void)?

    init(settings: AppSettings = AppSettings(), clipboard: Clipboard = Clipboard(),
         now: @escaping () -> ContinuousClock.Instant = { .now },
         makeSession: @escaping () -> KeychainSession = { KeychainSession() }) {
        self.settings = settings
        self.clipboard = clipboard
        self.now = now
        self.makeSession = makeSession
        settings.onLockTimeoutChange = { [weak self] in self?.armLockTimerIfIdle() }
    }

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
        let attempt = makeSession()
        session = attempt
        do {
            try await attempt.authenticate(reason: reason)
        } catch {
            guard session === attempt else { return false }
            attempt.invalidate()
            session = nil
            lockState = .locked
            if !(error is CancellationError) { errorMessage = error.localizedDescription }
            return false
        }
        // A lock or a newer unlock always wins, even while metadata is loading.
        guard session === attempt else { return false }
        await reloadAccounts()
        guard session === attempt else { return false }
        guard !Task.isCancelled else { lock(); return false }
        lockState = .unlocked
        armLockTimerIfIdle()
        return true
    }

    /// An expired authorization invalidates the entire session, including cached
    /// codes. Late failures from an earlier session must never lock a newer one.
    private func withAccess<T>(to session: KeychainSession, _ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch KeychainError.locked {
            if self.session === session { lock() }
            throw CancellationError()
        }
    }

    /// Keep-open and export each require their own, short-lived authorization.
    private func withFreshAuthentication<T>(reason: String,
                                            perform: (KeychainSession) async throws -> T) async throws -> T {
        guard let session, isUnlocked else { throw KeychainError.locked }
        let id = UUID()
        let temporary = makeSession()
        temporarySessions[id] = temporary
        defer {
            temporary.invalidate()
            temporarySessions[id] = nil
        }
        do {
            try await temporary.authenticate(reason: reason)
            guard self.session === session else { throw CancellationError() }
            return try await withAccess(to: session) { try await perform(temporary) }
        } catch {
            guard self.session === session, !Task.isCancelled else { throw CancellationError() }
            throw error
        }
    }

    func lock() {
        guard lockState != .locked else { return }
        cancelIdleTimer()
        keepOpenTask?.cancel()
        keepOpenTask = nil
        keepOpenUntil = nil
        session?.invalidate()
        session = nil
        temporarySessions.values.forEach { $0.invalidate() }
        temporarySessions.removeAll()
        isEditingAccounts = false
        copyTask?.cancel()
        copyTask = nil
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
        cancelIdleTimer()
    }

    func surfaceDidDisappear(isPanel: Bool = false) {
        activeSurfaces = max(0, activeSurfaces - 1)
        if isPanel {
            isPanelVisible = false
            copyTask?.cancel()
            copyTask = nil
            codeCache.removeAll()
            searchText = ""
            copiedAccountID = nil
        }
        armLockTimerIfIdle()
    }

    private func cancelIdleTimer() {
        idleSince = nil
        lockTask?.cancel()
        lockTask = nil
    }

    private func armLockTimerIfIdle() {
        guard isUnlocked, activeSurfaces == 0, keepOpenUntil == nil else { return }
        lockTask?.cancel()
        // Editing Settings doesn't count as activity. Keep time already spent idle.
        let current = now()
        let start = idleSince ?? current
        idleSince = start
        let deadline = start.advanced(by: .seconds(settings.lockTimeout))
        guard deadline > current else { lock(); return }
        // A single one-shot sleep: no repeating timer while idle.
        lockTask = Task { [weak self] in
            try? await Task.sleep(until: deadline, clock: .continuous)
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
            do {
                try await withFreshAuthentication(reason: reason) { _ in }
                guard isUnlocked, !Task.isCancelled else { return false }
            } catch {
                if !(error is CancellationError) { errorMessage = error.localizedDescription }
                return false
            }
        } else {
            guard await unlock(reason: reason) else { return false }
        }
        cancelIdleTimer()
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

    func cachedCode(for account: Account, at date: Date) -> String? {
        guard isUnlocked else { return nil }
        #if DEBUG
        if let demo = demoSecrets[account.id] {
            return TOTP.code(secret: SensitiveBytes(bytes: demo), at: date, parameters: account.parameters)
        }
        #endif
        let counter = TOTP.counter(at: date, period: account.parameters.period)
        guard let cached = codeCache[account.id], cached.counter == counter else { return nil }
        return cached.code
    }

    /// A delayed read may cross a code boundary, a panel close or a lock.
    /// Never publish that result into a different window or session.
    @discardableResult
    func loadCode(for account: Account) async -> String? {
        guard isPanelVisible, isUnlocked, !Task.isCancelled else { return nil }
        if let cached = cachedCode(for: account, at: .now) { return cached }
        guard let session else { return nil }
        let opening = panelOpenCount
        let period = account.parameters.period
        do {
            while true {
                let counter = TOTP.counter(at: .now, period: period)
                let code = try await withAccess(to: session) {
                    try await session.code(for: account, counter: counter)
                }
                guard !Task.isCancelled, self.session === session, isPanelVisible, panelOpenCount == opening,
                      accounts.contains(where: { $0.id == account.id }) else { return nil }
                guard TOTP.counter(at: .now, period: period) == counter else { continue }
                codeCache[account.id] = (counter, code)
                return code
            }
        } catch {
            guard !Task.isCancelled, self.session === session, isPanelVisible, panelOpenCount == opening else { return nil }
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func copyCode(for account: Account, onCopied: @escaping () -> Void) {
        copyTask?.cancel()
        copiedAccountID = nil
        copyTask = Task {
            guard let code = await loadCode(for: account), !Task.isCancelled else { return }
            guard clipboard.copy(code) else {
                errorMessage = String(localized: "AuthBar couldn’t copy the code to the clipboard. Try again.")
                return
            }
            copiedAccountID = account.id
            // A new copy, panel close or lock cancels this confirmation delay too.
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            guard !Task.isCancelled, isPanelVisible else { return }
            onCopied()
        }
    }

    // MARK: - Account management

    @discardableResult
    func reloadAccounts() async -> Bool {
        guard let session, !Task.isCancelled else { return false }
        loadRequest += 1
        let request = loadRequest
        do {
            let result = try await withAccess(to: session) { try await session.loadAccounts() }
            guard self.session === session, request == loadRequest, !Task.isCancelled else { return false }
            accounts = result.accounts
            accountLoadState = result.hasUnreadableItems ? .partial : .complete
            return true
        } catch {
            guard self.session === session, request == loadRequest, !Task.isCancelled else { return false }
            accountLoadState = .failed
            errorMessage = error.localizedDescription
            return false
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
        codeCache[account.id] = nil
        edit { try await $0.delete(account.id) }
    }

    private func save(_ changed: [Account]) {
        guard !changed.isEmpty else { return }
        edit { try await $0.update(changed) }
    }

    private func edit(_ operation: @escaping (KeychainSession) async throws -> Void) {
        guard let session, isUnlocked, !isEditingAccounts else { return }
        isEditingAccounts = true
        Task {
            do {
                try await withAccess(to: session) { try await operation(session) }
            } catch {
                guard self.session === session else { return }
                errorMessage = error.localizedDescription
            }
            guard self.session === session else { return }
            await reloadAccounts()
            if self.session === session { isEditingAccounts = false }
        }
    }

    // MARK: - Importing

    func existingDuplicates(among candidates: [ImportCandidate]) async throws -> Set<UUID> {
        #if DEBUG
        if BuildInfo.isDemoCapture { return [] }
        #endif
        guard let session, isUnlocked else { throw KeychainError.locked }
        let matches = try await withAccess(to: session) { try await session.duplicates(candidates, in: accounts) }
        guard self.session === session else { throw CancellationError() }
        return matches
    }

    struct ImportResult { let added: Int; let skipped: Int }

    func importAccounts(_ candidates: [ImportCandidate]) async throws -> ImportResult {
        guard let session, isUnlocked else { throw KeychainError.locked }
        let added: Int
        do {
            added = try await withAccess(to: session) { try await session.add(candidates) }
        } catch {
            await refreshAfterImport(session)
            throw error
        }
        await refreshAfterImport(session)
        try Task.checkCancellation()
        guard self.session === session else { throw CancellationError() }
        return ImportResult(added: added, skipped: candidates.count - added)
    }

    /// The window can close after any write, even the last one. Refresh in a
    /// separate task so cancellation cannot hide accounts that were saved.
    private func refreshAfterImport(_ session: KeychainSession) async {
        await Task {
            guard self.session === session else { return }
            await reloadAccounts()
        }.value
    }

    // MARK: - Exporting

    private func export<T: Sendable>(allowPartial: Bool, wipe: (inout T) -> Void,
                                     encode: @Sendable ([ExportEntry]) throws -> T) async throws -> T {
        guard let session, isUnlocked else { throw KeychainError.locked }
        guard !accounts.isEmpty else { throw ExportError.accountsChanged }
        guard accountLoadState.permitsExport(allowPartial: allowPartial) else { throw KeychainError.corruptItem }
        let reviewed = accounts
        var result = try await withFreshAuthentication(reason: AuthReason.export) { fresh in
            // Read metadata and secrets under the same authorization. A panel
            // refresh can run independently and must not be overwritten here.
            let request = loadRequest
            let snapshot = try await fresh.loadAccounts()
            try Task.checkCancellation()
            guard self.session === session else { throw CancellationError() }
            let state: AccountLoadState = snapshot.hasUnreadableItems ? .partial : .complete
            if request == loadRequest, accounts != snapshot.accounts || accountLoadState != state {
                loadRequest += 1
                accounts = snapshot.accounts
                accountLoadState = state
            }
            guard !snapshot.hasUnreadableItems || allowPartial else { throw KeychainError.corruptItem }
            guard snapshot.accounts == reviewed, accounts == reviewed,
                  accountLoadState.permitsExport(allowPartial: allowPartial) else { throw ExportError.accountsChanged }
            return try await fresh.export(snapshot.accounts, encode: encode)
        }
        guard !Task.isCancelled, self.session === session else {
            wipe(&result)
            throw CancellationError()
        }
        guard accounts == reviewed, accountLoadState.permitsExport(allowPartial: allowPartial) else {
            wipe(&result)
            throw ExportError.accountsChanged
        }
        return result
    }

    func makeBackup(passphrase: String, allowPartial: Bool) async throws -> Data {
        guard passphrase.count >= Backup.minimumPassphraseLength else { throw Backup.Error.passphraseTooShort }
        return try await export(allowPartial: allowPartial, wipe: { $0.wipe() }) {
            try Backup.encrypt($0, passphrase: passphrase)
        }
    }

    func makeGoogleExport(allowPartial: Bool) async throws -> GoogleMigration.Export {
        try await export(allowPartial: allowPartial, wipe: { $0.wipe() }) {
            try GoogleMigration.export($0)
        }
    }
}
