/// What the timer makes of a saved number, which a preference edited by hand can put out of range.
/// Settings shows the same value the timer runs with.
public enum ScheduleLimits {
    /// The longest a work interval, a break, a snooze, a grace period after a hold or the warning before a break can
    /// be, 99:59, so that the countdown shows two digits of minutes at most.
    public static let longestSeconds = 5999

    /// A work interval, a break length, the snooze length, a grace period's length or the warning's in seconds, from
    /// 0:01 to 99:59, or from 0 for a length that `canBeOff`, as a grace period's and the warning's can, which 0 turns
    /// off.
    public static func seconds(_ saved: Int, canBeOff: Bool = false) -> Int {
        min(longestSeconds, max(canBeOff ? 0 : 1, saved))
    }

    public static func shortBreaks(_ saved: Int) -> Int {
        max(1, saved)
    }

    /// A time of day in minutes after midnight, from 0:00 to 23:59.
    public static func timeOfDay(_ saved: Int) -> Int {
        min(24 * 60 - 1, max(0, saved))
    }
}
