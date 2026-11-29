import BradipoCore
import Foundation
import Testing

/// Friday 15 January 2027, at 9:00 in Rome.
private let fridayMorning = moment("2027-01-15T09:00:00+01:00")

/// What the menu writes for `fridayMorning` in a locale, in the styles it uses for when reminders are back. They're
/// in Rome's time zone wherever the tests run.
private struct MenuWords {
    let weekday, date, dateWithYear, time: String

    init(_ locale: Locale) {
        let format = Date.FormatStyle(locale: locale, calendar: rome, timeZone: rome.timeZone)
        weekday = fridayMorning.formatted(format.weekday(.wide))
        date = fridayMorning.formatted(format.day().month(.wide))
        dateWithYear = fridayMorning.formatted(format.day().month(.wide).year())
        time = fridayMorning.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale,
                                                        calendar: rome, timeZone: rome.timeZone))
    }
}

/// A calendar as the Days row in Settings uses it, to order the days and name them.
private func week(in locale: Locale) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.locale = locale
    return calendar
}

@Test func aGermanRegionGetsEnglishNamesInItsOwnOrderAndClock() {
    // System Settings set to German in Germany, and the English that the app's bundle offers.
    let locale = Locale.interface(current: Locale(identifier: "de_DE"), localization: "en")
    let words = MenuWords(locale)
    // Not "Freitag" or "15. Januar".
    #expect(words.weekday == "Friday")
    // English as written in Germany puts the day first, with the full stop of German dates.
    #expect(words.date == "15. January")
    #expect(words.dateWithYear == "15. January 2027")
    // The 24-hour clock, with no leading zero for the hour.
    #expect(words.time == "9:00")
    let calendar = week(in: locale)
    // Monday, as weeks start in Germany.
    #expect(calendar.firstWeekday == 2)
    // The checkbox for Monday, and what VoiceOver calls it. In German, "Mo" and "Montag".
    #expect(calendar.shortStandaloneWeekdaySymbols[1] == "Mon")
    #expect(calendar.standaloneWeekdaySymbols[1] == "Monday")
}

@Test func anItalianRegionKeepsItsClockAndWeek() {
    let locale = Locale.interface(current: Locale(identifier: "it_IT"), localization: "en")
    let words = MenuWords(locale)
    // Not "venerdì" or "15 gennaio".
    #expect(words.weekday == "Friday")
    #expect(words.date == "15 January")
    // English on its own, without the region, would write "9:00 AM" and start weeks on Sunday, as in the US.
    #expect(words.time == "9:00")
    let calendar = week(in: locale)
    #expect(calendar.firstWeekday == 2)
    // In Italian, "lun".
    #expect(calendar.shortStandaloneWeekdaySymbols[1] == "Mon")
}

@Test func englishInTheUSStaysAsItIs() {
    let locale = Locale.interface(current: Locale(identifier: "en_US"), localization: "en")
    let words = MenuWords(locale)
    #expect(words.weekday == "Friday")
    #expect(words.date == "January 15")
    #expect(words.dateWithYear == "January 15, 2027")
    // A narrow space that doesn't break keeps "AM" on the line of the time.
    #expect(words.time == "9:00\u{202F}AM")
    // Sunday.
    #expect(week(in: locale).firstWeekday == 1)
}

@Test func anotherVariantOfEnglishKeepsItsOwnWords() {
    // Australian English writes "am" in lower case. Swapped for the bundle's "en", the language would write "AM".
    let words = MenuWords(Locale.interface(current: Locale(identifier: "en_AU"), localization: "en"))
    #expect(words.time == "9:00\u{202F}am")
    #expect(words.date == "15 January")
}

@Test func aRegionWithoutAnEnglishOrderOfItsOwnStillHasItsClock() {
    let words = MenuWords(Locale.interface(current: Locale(identifier: "ja_JP"), localization: "en"))
    #expect(words.weekday == "Friday")
    // English has no date order for Japan, so the month comes first, as in the US. Japanese writes "1月15日".
    #expect(words.date == "January 15")
    // The 24-hour clock of Japan, where English in the US has "9:00 AM".
    #expect(words.time == "9:00")
}

@Test func theWordsAroundATimeAreInEnglishToo() {
    let words = MenuWords(Locale.interface(current: Locale(identifier: "ko_KR"), localization: "en"))
    // In Korean, "오전 9:00", with the word for the morning first.
    #expect(words.time == "9:00\u{202F}AM")
}

@Test func aWeekAndClockChosenInSystemSettingsCarryOver() {
    // A first day of the week or a clock chosen in System Settings reach the locale's components as these keywords.
    // Germany's own week starts on Monday, and its clock has 24 hours.
    let locale = Locale.interface(current: Locale(identifier: "de_DE@fw=sun;hours=h12"), localization: "en")
    // Sunday.
    #expect(week(in: locale).firstWeekday == 1)
    #expect(MenuWords(locale).time == "9:00\u{202F}AM")
    // The region's order of day and month still holds.
    #expect(MenuWords(locale).date == "15. January")
}
