import Foundation

/// The "keep open" window: how long it runs, how far it can be extended and how its countdown reads.
public enum KeepOpen {
    /// What starting a window grants, and what each extension adds.
    public static let duration: TimeInterval = 24 * 60 * 60
    /// The most time that can ever be left on a window.
    public static let limit: TimeInterval = 2 * duration

    /// An extension always adds the full duration, so it has to wait until that
    /// fits under the limit. Rounded, because the time left on a fresh window
    /// can come out a fraction of a second over.
    public static func canExtend(remaining: TimeInterval) -> Bool {
        remaining > 0 && remaining.rounded() <= limit - duration
    }

    /// The time left after an extension, or `nil` if it isn't allowed.
    public static func extended(remaining: TimeInterval) -> TimeInterval? {
        canExtend(remaining: remaining) ? min(remaining + duration, limit) : nil
    }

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

    /// Whole minutes left, rounded up like `remaining`: a fresh window reads
    /// 24 hours, and the last minute reads 1 until the deadline has passed.
    public static func minutes(until deadline: Date, now: Date) -> Int {
        max(0, Int((deadline.timeIntervalSince(now) / 60).rounded(.up)))
    }

    /// How the app words the day of the deadline: "today", "tomorrow" or, for an
    /// extended window, the name of the weekday.
    public enum EndDay: Sendable { case today, tomorrow, later }

    public static func endDay(of deadline: Date, now: Date, calendar: Calendar = .current) -> EndDay {
        if calendar.isDate(deadline, inSameDayAs: now) { return .today }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
              calendar.isDate(deadline, inSameDayAs: tomorrow) else { return .later }
        return .tomorrow
    }
}
