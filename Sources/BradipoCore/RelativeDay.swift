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

/// When a moment comes, seen from an earlier one: its day and the time on the clock, such as tomorrow and "9:00" for a
/// line that reads "Back tomorrow at 9:00".
public struct DayAndTime: Sendable {
    /// The day of the moment. Each of these has a line of its own, as a language can put other words around a weekday
    /// than around a date or tomorrow, such as the "il" that Italian puts before a date.
    public enum Day: Equatable, Sendable {
        /// Later the same day, where the time alone says when.
        case today
        case tomorrow
        /// A weekday such as "Monday".
        case weekday(String)
        /// A date such as "7 December", with its year when that isn't the year of the earlier moment.
        case date(String)
    }

    public let day: Day
    /// The time on the clock, such as "9:00" or "9:00 AM". A moment that isn't on a whole minute, as a link can ask
    /// for, also has the second the clock shows as it comes, as in "9:30:59", or "9:00:00" for half a second past 9:00.
    public let time: String

    /// Days and times are in the time zone and the calendar of `calendar`. `locale` sets the language and conventions
    /// of the weekday, the date and the time.
    public init(of moment: Date, from date: Date, in calendar: Calendar, locale: Locale = .interfaceDates) {
        // The formatter can round a fraction of a second up into the next second, and even the next day, as it shows
        // 23:59:59.9999999 as 0:00:00. The clock shows the start of the moment's second as the moment comes.
        let secondStart = calendar.dateInterval(of: .second, for: moment)?.start ?? moment
        let format = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
        day = switch RelativeDay(of: moment, from: date, in: calendar) {
        case .today: .today
        case .tomorrow: .tomorrow
        case .weekday: .weekday(secondStart.formatted(format.weekday(.wide)))
        case .date(withYear: false): .date(secondStart.formatted(format.day().month(.wide)))
        case .date(withYear: true): .date(secondStart.formatted(format.day().month(.wide).year()))
        }
        // "9:30" for 9:30:59 would read as gone by as soon as the clock shows 9:30.
        let onTheMinute = calendar.dateInterval(of: .minute, for: moment)?.start == moment
        time = secondStart.formatted(Date.FormatStyle(date: .omitted, time: onTheMinute ? .shortened : .standard,
                                                      locale: locale, calendar: calendar, timeZone: calendar.timeZone))
    }
}
