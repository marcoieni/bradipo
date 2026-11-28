import Foundation

/// How to name the day of a moment to someone who reads the name at an earlier one, so that it can't be taken for
/// another day.
public enum RelativeDay: Equatable, Sendable {
    /// Later the same day, where the time alone says when.
    case today
    case tomorrow
    /// Two to six days ahead, where the weekday's name is enough, as in "Monday".
    case weekday
    /// A week or more ahead. From there on a weekday's name would also fit an earlier day, starting with today's own.
    /// The date needs its year when that isn't the year of the earlier moment.
    case date(withYear: Bool)

    public init(of moment: Date, from date: Date, in calendar: Calendar) {
        // Each day begins as the one before it ends, so the days ahead are the ends of days that the moment has
        // reached. Counting days between their starts goes wrong when a day starts late, such as at 1:00 after a
        // skipped midnight, and adding days to `date` can land in a skipped hour, on a later day or at a later time.
        var daysAhead = 0
        var dayEnd = calendar.dateInterval(of: .day, for: date)?.end
        // Not `moment >= end`: `Date`'s `>=` is new in macOS 27.2, and CI tests on an older macOS.
        while let end = dayEnd, !(moment < end), daysAhead < 7 {
            daysAhead += 1
            dayEnd = calendar.dateInterval(of: .day, for: end)?.end
        }
        self = switch daysAhead {
        case 0: .today
        case 1: .tomorrow
        case 2...6: .weekday
        default: .date(withYear: !calendar.isDate(moment, equalTo: date, toGranularity: .year))
        }
    }
}
