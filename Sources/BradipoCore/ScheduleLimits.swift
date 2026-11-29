/// What the timer makes of a saved number, which a preference edited by hand can put out of range.
/// Settings shows the same value the timer runs with.
public enum ScheduleLimits {
    /// A work interval, a break length or the snooze length in seconds, from 0:01 to 99:59.
    public static func seconds(_ saved: Int) -> Int {
        min(5999, max(1, saved))
    }

    public static func shortBreaks(_ saved: Int) -> Int {
        max(1, saved)
    }

    /// A time of day in minutes after midnight, from 0:00 to 23:59.
    public static func timeOfDay(_ saved: Int) -> Int {
        min(24 * 60 - 1, max(0, saved))
    }

    /// Without a day, reminders would never come back, so that brings back the default days.
    public static func workingDays(_ saved: Int) -> DaysOfWeek {
        let days = DaysOfWeek(rawValue: saved).intersection(.everyDay)
        return days.isEmpty ? .mondayToFriday : days
    }
}
