import AppKit

/// Reports sleep, display sleep, screen lock/screensaver and fast user
/// switching, plus wake and clock changes for deadline checks.
@MainActor
final class SystemLockObserver {
    enum Event: Sendable {
        /// Sleep, display sleep, screen lock or screensaver: the same person comes back.
        case away
        /// Fast user switching: someone else is at the Mac.
        case userSwitch
        case checkDeadline
    }

    private var tokens: [(NotificationCenter, NSObjectProtocol)] = []

    init(onLock: @escaping @MainActor (Event) -> Void) {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        func handler(_ event: Event) -> @Sendable (Notification) -> Void {
            { _ in MainActor.assumeIsolated { onLock(event) } }
        }
        for (name, event) in [(NSWorkspace.willSleepNotification, Event.away),
                              (NSWorkspace.screensDidSleepNotification, .away),
                              (NSWorkspace.didWakeNotification, .checkDeadline),
                              (NSWorkspace.sessionDidResignActiveNotification, .userSwitch)] {
            tokens.append((workspace, workspace.addObserver(forName: name, object: nil, queue: .main,
                                                            using: handler(event))))
        }
        let center = NotificationCenter.default
        tokens.append((center, center.addObserver(forName: .NSSystemClockDidChange, object: nil, queue: .main,
                                                  using: handler(.checkDeadline))))
        for name in ["com.apple.screenIsLocked", "com.apple.screensaver.didstart"] {
            let token = distributed.addObserver(forName: .init(name), object: nil, queue: .main, using: handler(.away))
            tokens.append((distributed, token))
        }
    }
    // Observers live for the app's lifetime, so they are never removed.
}
