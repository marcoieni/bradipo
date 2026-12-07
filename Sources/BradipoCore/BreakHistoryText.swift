import Foundation

/// The words for a day of the break history in Settings. Like the history, they say what the reminder did, such as
/// that a break ran its full length or was snoozed, since bradipo can't tell whether anyone rested. They add no
/// scores, streaks or goals.
public struct BreakHistoryText: Sendable {
    /// "Today", "Yesterday", or the name of the weekday, as in "Wednesday", which is enough for the days of the last
    /// week.
    public let name: String
    /// The day's name at the head of its column in the table of the week: "Today", or the short name of the weekday,
    /// as in "Wed".
    public let shortName: String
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
        let weekday = calendar.component(.weekday, from: day.start) - 1
        name = switch daysAgo {
        case 0: String(bradipo: "Today", locale: locale)
        case 1: String(bradipo: "Yesterday", locale: locale)
        // The name starts a row, so a language that writes a weekday in lowercase in a sentence can capitalize it
        // here, as Italian writes "Lunedì".
        default: calendar.weekdayNames(in: locale, context: .listItem)[weekday]
        }
        // Capitalized like Today beside it, where a language writes a short name in lowercase by itself, as Finnish
        // writes "ma" for Monday.
        shortName = daysAgo == 0 ? String(bradipo: "Today", locale: locale)
            : calendar.weekdayNames(in: locale, context: .beginningOfSentence, short: true)[weekday]
        let said = Outcome.allCases.compactMap { outcome in
            let count = outcome.count(on: day)
            return count > 0 ? outcome.phrase(count, locale: locale) : nil
        }
        counts = said.isEmpty ? [String(bradipo: "No breaks", locale: locale)] : said
    }

    /// The words for the table of the last week in Settings, which has a column for each day and a row for each way
    /// that breaks ended, so that the days can be compared at a glance.
    public struct Week: Sendable {
        /// A row of the table: what the breaks did, and how many did it on each day.
        public struct Row: Sendable {
            /// What the breaks did, without a count, such as "Snoozed".
            public let name: String
            /// How many breaks did it on each day, in the order of the columns. A day with none keeps its zero, so
            /// that each count stays in its place.
            public let counts: [Int]

            /// The counts as bradipo writes numbers, as in "4", in every language, as the list of the days says them.
            public var numbers: [String] {
                counts.map(\.written.description)
            }
        }

        /// The days of the columns, oldest first and today last, as a week runs in Screen Time.
        public let days: [BreakHistoryText]
        /// The ways that the breaks of some day of the week ended, in the order that a day lists them. A way that
        /// none of them ended is left out, so a week without breaks has no rows.
        public let rows: [Row]

        /// - Parameters:
        ///   - days: The days, newest first, as `BreakHistory.recentDays` lists them.
        ///   - calendar: The calendar of the days, in whose time zone a day's weekday is the one it starts on.
        ///   - locale: The language of the words and of the weekdays' names.
        public init(_ days: [BreakHistory.Day], in calendar: Calendar, locale: Locale = .interface) {
            let columns = Array(days.indices.reversed())
            self.days = columns.map { BreakHistoryText(for: days[$0], daysAgo: $0, in: calendar, locale: locale) }
            rows = Outcome.allCases.compactMap { outcome in
                let counts = columns.map { outcome.count(on: days[$0]) }
                guard counts.contains(where: { $0 > 0 }) else { return nil }
                return Row(name: outcome.name(locale: locale), counts: counts)
            }
        }
    }
}

/// A way that a day's breaks ended, or time away that counted as the long break, which isn't a break that ran, in the
/// order that the history lists them.
private enum Outcome: CaseIterable {
    case ranFullLength, stopped, snoozed, endedByTimeAway, timeAwayCountedAsLongBreak

    func count(on day: BreakHistory.Day) -> Int {
        switch self {
        case .ranFullLength: day.ranFullLength
        case .stopped: day.stopped
        case .snoozed: day.snoozed
        case .endedByTimeAway: day.endedByTimeAway
        case .timeAwayCountedAsLongBreak: day.timeAwayCountedAsLongBreak
        }
    }

    /// The words for a day's count, such as "4 ran their full length".
    func phrase(_ count: Int, locale: Locale) -> String {
        switch self {
        case .ranFullLength: String(bradipo: "\(number: count) ran their full length", locale: locale)
        case .stopped: String(bradipo: "\(number: count) stopped", locale: locale)
        case .snoozed: String(bradipo: "\(number: count) snoozed", locale: locale)
        case .endedByTimeAway: String(bradipo: "\(number: count) ended by time away", locale: locale)
        case .timeAwayCountedAsLongBreak:
            String(bradipo: "\(number: count) long breaks counted from time away", locale: locale)
        }
    }

    /// The name of the outcome's row in the table of the week, which is its words without a count.
    func name(locale: Locale) -> String {
        switch self {
        case .ranFullLength: String(bradipo: "Ran their full length", locale: locale)
        case .stopped: String(bradipo: "Stopped", locale: locale)
        case .snoozed: String(bradipo: "Snoozed", locale: locale)
        case .endedByTimeAway: String(bradipo: "Ended by time away", locale: locale)
        case .timeAwayCountedAsLongBreak: String(bradipo: "Long breaks counted from time away", locale: locale)
        }
    }
}
