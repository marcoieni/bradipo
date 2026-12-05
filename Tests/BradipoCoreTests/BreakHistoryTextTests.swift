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
    BreakHistory(entries: entries).recentDays(BreakHistoryText.recentDayCount, at: now, in: rome)
}

/// The words for the day `daysAgo` days before Monday 30 November, of a history of `entries`, in English.
private func text(daysAgo: Int, of entries: [Entry] = [], locale: Locale = english) -> BreakHistoryText {
    BreakHistoryText(for: days(entries)[daysAgo], daysAgo: daysAgo, in: rome, locale: locale)
}

// MARK: - The menu

@Test func theMenuSaysNothingOfADayWithoutBreaks() {
    #expect(BreakHistoryText.menuLine(for: days([])[0], locale: english) == nil)
    // Yesterday's breaks aren't today's.
    #expect(BreakHistoryText.menuLine(for: days([shortBreak(at: "2026-11-29T10:00:00", ended: .ranFullLength)])[0],
                                      locale: english) == nil)
    // No break ran while time away counted as the long break, so there's no break to count.
    #expect(BreakHistoryText.menuLine(for: days([timeAway(at: "2026-11-30T12:00:00")])[0], locale: english) == nil)
}

@Test func theMenuCountsEveryBreakThatStartedTodayHoweverItEnded() {
    let today = days([
        shortBreak(at: "2026-11-30T09:20:00", ended: .ranFullLength),
        shortBreak(at: "2026-11-30T09:40:00", ended: .stopped),
        shortBreak(at: "2026-11-30T10:00:00", ended: .timeAway),
        // Not a break, so it isn't among them.
        timeAway(at: "2026-11-30T12:00:00"),
    ])[0]
    // Only snoozed breaks are told apart, as they come back and so add to the count.
    #expect(BreakHistoryText.menuLine(for: today, locale: english) == "Today: 3 breaks")
}

@Test func theMenuSaysHowManyOfTodaysBreaksWereSnoozed() {
    let today = days([
        shortBreak(at: "2026-11-30T09:20:00", ended: .snoozed),
        // The snoozed break came back as a break of its own.
        shortBreak(at: "2026-11-30T09:22:00", ended: .ranFullLength),
    ])[0]
    #expect(BreakHistoryText.menuLine(for: today, locale: english) == "Today: 2 breaks · 1 snoozed")
    // Word for word as the screenshots of the menu show it, now that one string of the table says both counts.
    #expect(menuLine(5, snoozed: 1, locale: english) == "Today: 6 breaks · 1 snoozed")
}

@Test func theMenuSaysOneBreakInTheSingular() {
    let today = days([shortBreak(at: "2026-11-30T09:20:00", ended: .snoozed)])[0]
    #expect(BreakHistoryText.menuLine(for: today, locale: english) == "Today: 1 break · 1 snoozed")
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

@Test func theSettingsSayHowLongTheHistoryKeepsBreaksAndHowManyDaysTheyList() {
    // The numbers are written out in the strings tables of every language, so a change to either has to change them.
    let retentionDays = Int(BreakHistory.retention / (24 * 60 * 60))
    #expect(Setting.keepHistory.detail(in: english) == "Kept only on this Mac, for \(retentionDays) days.")
    #expect(Setting.recentDays.title(in: english) == "The last \(BreakHistoryText.recentDayCount) days")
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

/// Today's line in the menu for `count` breaks that ran their full length and `snoozed` more that were snoozed.
private func menuLine(_ count: Int, snoozed: Int = 0, locale: Locale) -> String? {
    let entries = breaks(count, from: "2026-11-30T09:00:00", ended: .ranFullLength)
        + breaks(snoozed, from: "2026-11-30T11:00:00", ended: .snoozed)
    return BreakHistoryText.menuLine(for: days(entries)[0], locale: locale)
}

@Test func russianCountsOfBreaksFollowTheLastDigits() {
    let russian = Locale(identifier: "ru")
    // One for 1 and 21, few for 2 to 4, many for 5 to 20.
    #expect(menuLine(1, locale: russian) == "Сегодня: 1 перерыв")
    #expect(menuLine(3, locale: russian) == "Сегодня: 3 перерыва")
    #expect(menuLine(5, locale: russian) == "Сегодня: 5 перерывов")
    #expect(menuLine(21, locale: russian) == "Сегодня: 21 перерыв")
    // The snoozed breaks are among the day's breaks, and agree with the word for them that the line leaves out. Each
    // count takes its own form, though one string says both.
    #expect(menuLine(1, snoozed: 1, locale: russian) == "Сегодня: 2 перерыва · 1 отложен")
    #expect(menuLine(1, snoozed: 2, locale: russian) == "Сегодня: 3 перерыва · 2 отложены")
    #expect(menuLine(4, snoozed: 1, locale: russian) == "Сегодня: 5 перерывов · 1 отложен")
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
