import AuthBarCore
import Foundation

/// A wall-clock deadline bounds the prepared codes. The continuous clock
/// prevents clock changes or sleep from extending the authorization.
struct KeepOpenWindow: Sendable {
    let start: Date
    let end: Date
    let deadline: ContinuousClock.Instant
    let now: @Sendable () -> ContinuousClock.Instant
    let wallNow: @Sendable () -> Date

    init(now: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
         wallNow: @escaping @Sendable () -> Date = { .now }) {
        self.now = now
        self.wallNow = wallNow
        start = wallNow()
        end = start.addingTimeInterval(KeepOpen.duration)
        deadline = now().advanced(by: .seconds(KeepOpen.duration))
    }

    var expired: Bool { now() >= deadline || wallNow() >= end }

    var displayEnd: Date {
        let left = now().duration(to: deadline).components
        return min(end, wallNow().addingTimeInterval(Double(left.seconds) + Double(left.attoseconds) / 1e18))
    }
}
