import Foundation

/// The 24-hour "keep open" window: how long it runs and how its countdown reads.
public enum KeepOpen {
    public static let duration: TimeInterval = 24 * 60 * 60

    /// Time left, split for a countdown display.
    public struct Remaining: Equatable, Sendable {
        public let hours: Int
        public let minutes: Int
        public let seconds: Int

        public var isOver: Bool { hours == 0 && minutes == 0 && seconds == 0 }
    }

    /// Rounded up to the whole second, so a fresh window reads 24:00:00 and the
    /// display reaches zero only once the deadline has passed.
    public static func remaining(until deadline: Date, now: Date) -> Remaining {
        let total = max(0, Int(deadline.timeIntervalSince(now).rounded(.up)))
        return Remaining(hours: total / 3600, minutes: total % 3600 / 60, seconds: total % 60)
    }

    /// Whether the deadline falls on the current day. A fresh window ends
    /// tomorrow; the app words the deadline as "today at 14:32" once this is true.
    public static func endsToday(_ deadline: Date, now: Date, calendar: Calendar = .current) -> Bool {
        calendar.isDate(deadline, inSameDayAs: now)
    }
}
