import Foundation

/// The words for a day of the break history in Settings, and for today's in the menu. Like the history, they say what
/// the reminder did, such as that a break ran its full length or was snoozed, since bradipo can't tell whether anyone
/// rested. They add no scores, streaks or goals.
public struct BreakHistoryText: Sendable {
    /// How many days Settings lists, today and the days before it.
    public static let recentDayCount = 7

    /// "Today", "Yesterday", or the name of the weekday, as in "Wednesday", which is enough for the days of the last
    /// week.
    public let name: String
    /// What the day's breaks did, each on a line of its own in this order, leaving out what none did: "4 ran their full
    /// length", "1 stopped", "1 snoozed", "1 ended by time away", and "1 long break counted from time away", which
    /// isn't a break that ran. "No breaks" for a day with none of them.
    public let counts: [String]

    /// What VoiceOver reads for the day, its name and its counts as one, such as "Today, 4 ran their full length,
    /// 1 snoozed".
    public var accessibilityLabel: String {
        ([name] + counts).joined(separator: ", ")
    }

    /// - Parameters:
    ///   - daysAgo: How many days before today the day is, 0 for today, as `BreakHistory.recentDays` lists them.
    ///   - calendar: The calendar of the days, in whose time zone the day's weekday is the one it starts on.
    ///   - locale: The language of the words and of the weekday's name.
    public init(for day: BreakHistory.Day, daysAgo: Int, in calendar: Calendar, locale: Locale = .interface) {
        name = switch daysAgo {
        case 0: String(bradipo: "Today", locale: locale)
        case 1: String(bradipo: "Yesterday", locale: locale)
        // The name starts a row, so a language that writes a weekday in lowercase in a sentence can capitalize it
        // here, as Italian writes "Lunedì".
        default:
            calendar.weekdayNames(in: locale, context: .listItem)[calendar.component(.weekday, from: day.start) - 1]
        }
        let counts: [(Int, String.LocalizationValue)] = [
            (day.ranFullLength, "\(number: day.ranFullLength) ran their full length"),
            (day.stopped, "\(number: day.stopped) stopped"),
            (day.snoozed, "\(number: day.snoozed) snoozed"),
            (day.endedByTimeAway, "\(number: day.endedByTimeAway) ended by time away"),
            (day.timeAwayCountedAsLongBreak,
             "\(number: day.timeAwayCountedAsLongBreak) long breaks counted from time away"),
        ]
        let said = counts.filter { $0.0 > 0 }.map { String(bradipo: $0.1, locale: locale) }
        self.counts = said.isEmpty ? [String(bradipo: "No breaks", locale: locale)] : said
    }

    /// The line under the timer in the menu, such as "Today: 6 breaks · 1 snoozed", or nil until a break that started
    /// today has ended, when there's nothing to say.
    ///
    /// It counts the breaks that started today and have ended, however each ended, as `BreakHistory.Day.breaks` does,
    /// and how many of them were snoozed, if any. The history records a break as it ends, so the one that's running
    /// counts only then. A snoozed break comes back as a break of its own, so they're why the count can be more than
    /// the breaks someone remembers. Time away that counted as the long break isn't a break that ran, so it isn't
    /// among them.
    public static func menuLine(for today: BreakHistory.Day, locale: Locale = .interface) -> String? {
        guard today.breaks > 0 else { return nil }
        guard today.snoozed > 0 else { return String(bradipo: "Today: \(number: today.breaks) breaks", locale: locale) }
        // One string for both counts, so a language can put them in its own order and join them its own way.
        return String(bradipo: "Today: \(number: today.breaks) breaks · \(number: today.snoozed) snoozed",
                      locale: locale)
    }
}
