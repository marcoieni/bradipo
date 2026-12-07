import BradipoCore
import Foundation
import Testing

private typealias Entry = BreakHistory.Entry

/// 15:00 on Monday 30 November 2026 in Rome, when the history is read.
private let now = moment("2026-11-30T15:00:00+01:00")

private let english = Locale(identifier: "en")

/// A short break that came due at `start`, a moment in Rome such as "2026-11-30T10:00:00", and ended a minute later
/// as `ended` says.
private func shortBreak(at start: String, ended: BreakEnd) -> Entry {
    let start = moment("\(start)+01:00")
    return Entry(start: start, end: start.addingTimeInterval(60), outcome: .break(.short, started: .due, ended: ended))
}

/// Time away from `start`, a moment in Rome, for an hour, that counted as the long break.
private func timeAway(at start: String) -> Entry {
    let start = moment("\(start)+01:00")
    return Entry(start: start, end: start.addingTimeInterval(60 * 60), outcome: .timeAwayCountedAsLongBreak)
}

/// The last week of a history of `entries`, read in Rome at 15:00 on Monday 30 November, newest first.
private func days(_ entries: [Entry]) -> [BreakHistory.Day] {
    BreakHistory(entries: entries).recentDays(BreakHistory.dayCount, at: now, in: rome)
}

/// The words for the day `daysAgo` days before Monday 30 November, of a history of `entries`, in English.
private func text(daysAgo: Int, of entries: [Entry] = [], locale: Locale = english) -> BreakHistoryText {
    BreakHistoryText(for: days(entries)[daysAgo], daysAgo: daysAgo, in: rome, locale: locale)
}

// MARK: - The days in Settings

@Test func theFirstTwoDaysAreTodayAndYesterdayAndTheOthersTheirWeekdays() {
    #expect(text(daysAgo: 0).name == "Today")
    #expect(text(daysAgo: 1).name == "Yesterday")
    // 28 November 2026 is a Saturday, and the week back from Monday ends on the Tuesday before.
    #expect(text(daysAgo: 2).name == "Saturday")
    #expect(text(daysAgo: 6).name == "Tuesday")
}

@Test func aWeekdayStartsItsRowWithACapitalWhereTheLanguageAsksForOne() {
    // Italian writes "sabato" in a sentence, but the name starts a row here.
    let italian = Locale(identifier: "it")
    #expect(text(daysAgo: 2, locale: italian).name == "Sabato")
}

@Test func aWeekdayIsTheOneTheDayStartsOnInTheCalendarsTimeZone() {
    // 23:30 on Saturday in Rome is already 7:30 on Sunday in Tokyo, where the history is read. The day is named as if
    // it were two days before today there.
    let tokyo = calendar(in: "Asia/Tokyo")
    let day = BreakHistory().recentDays(1, at: moment("2026-11-28T23:30:00+01:00"), in: tokyo)[0]
    #expect(BreakHistoryText(for: day, daysAgo: 2, in: tokyo, locale: english).name == "Sunday")
}

@Test func aDayListsWhatItsBreaksDidAndLeavesOutWhatNoneDid() {
    let today = text(daysAgo: 0, of: [
        shortBreak(at: "2026-11-30T09:20:00", ended: .ranFullLength),
        shortBreak(at: "2026-11-30T09:40:00", ended: .snoozed),
        shortBreak(at: "2026-11-30T09:42:00", ended: .ranFullLength),
    ])
    #expect(today.counts == ["2 ran their full length", "1 snoozed"])
    // VoiceOver reads the day as one.
    #expect(today.accessibilityLabel == "Today, 2 ran their full length, 1 snoozed")
}

@Test func aDayListsEveryOutcomeInTheSameOrder() {
    // Added in another order than they're listed.
    let yesterday = text(daysAgo: 1, of: [
        timeAway(at: "2026-11-29T13:00:00"),
        shortBreak(at: "2026-11-29T09:20:00", ended: .timeAway),
        shortBreak(at: "2026-11-29T09:40:00", ended: .snoozed),
        shortBreak(at: "2026-11-29T10:00:00", ended: .stopped),
        shortBreak(at: "2026-11-29T10:20:00", ended: .ranFullLength),
    ])
    #expect(yesterday.counts == [
        "1 ran its full length", "1 stopped", "1 snoozed", "1 ended by time away",
        "1 long break counted from time away",
    ])
}

@Test func aDayWithOnlyTimeAwayThatCountedAsTheLongBreakSaysSo() {
    let today = text(daysAgo: 0, of: [timeAway(at: "2026-11-30T12:00:00"), timeAway(at: "2026-11-30T14:00:00")])
    #expect(today.counts == ["2 long breaks counted from time away"])
}

@Test func aDayWithNothingSaysSoBriefly() {
    let saturday = text(daysAgo: 2, of: [shortBreak(at: "2026-11-30T09:20:00", ended: .ranFullLength)])
    #expect(saturday.counts == ["No breaks"])
    #expect(saturday.accessibilityLabel == "Saturday, No breaks")
}

// MARK: - The week as a table

/// The table of the last week of a history of `entries`, read in Rome at 15:00 on Monday 30 November.
private func week(of entries: [Entry] = [], locale: Locale = english) -> BreakHistoryText.Week {
    BreakHistoryText.Week(days(entries), in: rome, locale: locale)
}

@Test func theWeekRunsFromItsOldestDayToToday() {
    // The week back from Monday 30 November starts on the Tuesday before. Each column is headed by the short name of
    // its weekday, and today's by Today.
    let days = week().days
    #expect(days.map(\.shortName) == ["Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Today"])
    #expect(days.map(\.name) == ["Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Yesterday", "Today"])
    let german = week(locale: Locale(identifier: "de")).days
    #expect(german.map(\.shortName) == ["Di", "Mi", "Do", "Fr", "Sa", "So", "Heute"])
}

@Test func aShortWeekdayNameIsCapitalizedLikeTodayBesideIt() {
    // Finnish writes "ti" for Tuesday by itself, but Today is "Tänään".
    let finnish = week(locale: Locale(identifier: "fi")).days
    #expect(finnish.map(\.shortName) == ["Ti", "Ke", "To", "Pe", "La", "Su", "Tänään"])
}

@Test func theWeekHasARowForEachWayThatSomeDaysBreaksEnded() {
    let rows = week(of: [
        shortBreak(at: "2026-11-30T09:20:00", ended: .ranFullLength),
        shortBreak(at: "2026-11-30T09:40:00", ended: .snoozed),
        shortBreak(at: "2026-11-30T10:00:00", ended: .ranFullLength),
        shortBreak(at: "2026-11-28T09:20:00", ended: .snoozed),
    ]).rows
    // No break of the week was stopped or ended by time away, and no time away counted as the long break.
    #expect(rows.map(\.name) == ["Ran their full length", "Snoozed"])
    // A day without any keeps its zero, so each count stays under its day.
    #expect(rows.map(\.counts) == [[0, 0, 0, 0, 0, 0, 2], [0, 0, 0, 0, 1, 0, 1]])
    #expect(rows.map(\.numbers) == [["0", "0", "0", "0", "0", "0", "2"], ["0", "0", "0", "0", "1", "0", "1"]])
}

@Test func theWeekListsEveryWayInTheOrderThatADayDoes() {
    let rows = week(of: [
        timeAway(at: "2026-11-27T13:00:00"),
        shortBreak(at: "2026-11-29T09:20:00", ended: .timeAway),
        shortBreak(at: "2026-11-24T09:40:00", ended: .snoozed),
        shortBreak(at: "2026-11-30T10:00:00", ended: .stopped),
        shortBreak(at: "2026-11-25T10:20:00", ended: .ranFullLength),
    ]).rows
    #expect(rows.map(\.name) == [
        "Ran their full length", "Stopped", "Snoozed", "Ended by time away", "Long breaks counted from time away",
    ])
    #expect(rows.map(\.counts) == [
        [0, 1, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 0, 1],
        [1, 0, 0, 0, 0, 0, 0],
        [0, 0, 0, 0, 0, 1, 0],
        [0, 0, 0, 1, 0, 0, 0],
    ])
}

@Test func aWeekWithoutBreaksHasNoRows() {
    // A break of the Monday before is no longer in the week. Settings says No breaks once for the whole week.
    #expect(week(of: [shortBreak(at: "2026-11-23T09:20:00", ended: .ranFullLength)]).rows.isEmpty)
    #expect(week().days.count == BreakHistory.dayCount)
}

@Test func theWeeksNumbersAreInWesternDigitsWithoutGrouping() {
    // As the list of the days and VoiceOver say them, though Persian has its own digits.
    let persian = week(of: breaks(12, from: "2026-11-30T09:00:00", ended: .snoozed), locale: Locale(identifier: "fa"))
    #expect(persian.rows.map(\.name) == ["به تعویق افتاد"])
    #expect(persian.rows.map(\.numbers) == [["0", "0", "0", "0", "0", "0", "12"]])
    // Foundation puts invisible directionality isolates around the number in Persian text.
    #expect(persian.days.last?.counts == ["\u{2068}12\u{2069} به تعویق افتاد"])
    // Formatted for German, it would be "1.200".
    let many = breaks(1200, from: "2026-11-30T00:00:00", ended: .ranFullLength)
    #expect(week(of: many, locale: Locale(identifier: "de")).rows[0].numbers.last == "1200")
}

@Test func theSettingsSayHowManyDaysTheHistoryKeeps() {
    // The number is written out in the strings tables of every language, so a change to it has to change them.
    #expect(Setting.recentDays.title(in: english) == "The last \(BreakHistory.dayCount) days")
}

// MARK: - Counts in other languages

/// `count` short breaks that started a minute apart from `start`, a moment in Rome, and ended as `ended` says.
private func breaks(_ count: Int, from start: String, ended: BreakEnd) -> [Entry] {
    let first = moment("\(start)+01:00")
    return (0..<count).map {
        Entry(start: first.addingTimeInterval(Double($0) * 60), end: first.addingTimeInterval(Double($0) * 60 + 30),
              outcome: .break(.short, started: .due, ended: ended))
    }
}

@Test func russianCountsOfBreaksFollowTheLastDigits() {
    let russian = Locale(identifier: "ru")
    /// Today's counts of `count` breaks that were snoozed.
    func counts(_ count: Int) -> [String] {
        text(daysAgo: 0, of: breaks(count, from: "2026-11-30T09:00:00", ended: .snoozed), locale: russian).counts
    }
    // One for 1 and 21, and another form for 2 to 20.
    #expect(counts(1) == ["1 отложен"])
    #expect(counts(3) == ["3 отложены"])
    #expect(counts(5) == ["5 отложены"])
    #expect(counts(21) == ["21 отложен"])
}

@Test func arabicCountsOfBreaksSpellOutOneAndTwo() {
    let arabic = Locale(identifier: "ar")
    /// Today's counts of `count` breaks that ran their full length.
    func counts(_ count: Int) -> [String] {
        // Foundation can surround a Western number in Arabic text with invisible directionality isolates.
        text(daysAgo: 0, of: breaks(count, from: "2026-11-30T09:00:00", ended: .ranFullLength), locale: arabic).counts
            .map { $0.replacingOccurrences(of: "\u{2068}", with: "").replacingOccurrences(of: "\u{2069}", with: "") }
    }
    #expect(counts(1) == ["استراحة واحدة استمرت حتى نهاية مدتها"])
    #expect(counts(2) == ["استراحتان استمرتا حتى نهاية مدتهما"])
    #expect(counts(3) == ["3 استراحات استمرت حتى نهاية مدتها"])
    // From 11, the noun is singular again.
    #expect(counts(11) == ["11 استراحة استمرت حتى نهاية مدتها"])
    #expect(text(daysAgo: 0, locale: arabic).name == "اليوم")
}

@Test func slovenianCountsOfBreaksHaveADual() {
    let slovenian = Locale(identifier: "sl")
    /// Today's counts of `count` breaks that were snoozed.
    func counts(_ count: Int) -> [String] {
        text(daysAgo: 0, of: breaks(count, from: "2026-11-30T09:00:00", ended: .snoozed), locale: slovenian).counts
    }
    #expect(counts(1) == ["1 preložen"])
    #expect(counts(2) == ["2 preložena"])
    #expect(counts(3) == ["3 preloženi"])
    #expect(counts(5) == ["5 preloženih"])
}
