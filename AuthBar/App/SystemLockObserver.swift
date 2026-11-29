import AppKit

/// Locks immediately on sleep, display sleep, screen lock/screensaver and
/// fast user switching.
@MainActor
final class SystemLockObserver {
    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []

    init(onLock: @escaping @MainActor () -> Void) {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        let handler: @Sendable (Notification) -> Void = { _ in
            MainActor.assumeIsolated { onLock() }
        }
        for name in [NSWorkspace.willSleepNotification,
                     NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            tokens.append((workspace, workspace.addObserver(forName: name, object: nil, queue: .main, using: handler)))
        }
        for name in ["com.apple.screenIsLocked", "com.apple.screensaver.didstart"] {
            let token = distributed.addObserver(forName: .init(name), object: nil, queue: .main, using: handler)
            tokens.append((distributed, token))
        }
    }
    // Observers live for the app's lifetime, so they are never removed.
}
