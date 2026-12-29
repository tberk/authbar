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
         wallNow: @escaping @Sendable () -> Date = { .now },
         length: TimeInterval = KeepOpen.duration) {
        self.now = now
        self.wallNow = wallNow
        start = wallNow()
        end = start.addingTimeInterval(length)
        deadline = now().advanced(by: .seconds(length))
    }

    var expired: Bool { now() >= deadline || wallNow() >= end }

    var displayEnd: Date {
        let left = now().duration(to: deadline).components
        return min(end, wallNow().addingTimeInterval(Double(left.seconds) + Double(left.attoseconds) / 1e18))
    }

    private var remaining: TimeInterval { displayEnd.timeIntervalSince(wallNow()) }

    var fractionLeft: Double { min(1, max(0, remaining / end.timeIntervalSince(start))) }

    var canExtend: Bool { !expired && KeepOpen.canExtend(remaining: remaining) }

    /// A window that starts now and lasts a day longer than what is left of this
    /// one. Built from the shorter of the two clocks, so changing the Mac's
    /// clock between extensions can't add up to more than the limit.
    func extended() -> KeepOpenWindow? {
        guard !expired, let length = KeepOpen.extended(remaining: remaining) else { return nil }
        return KeepOpenWindow(now: now, wallNow: wallNow, length: length)
    }
}
