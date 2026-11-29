import BradipoCore
import Foundation
import Testing

/// Friday 15 January 2027, at 9:00 in Rome.
private let fridayMorning = moment("2027-01-15T09:00:00+01:00")
/// The evening of the same day, which tells a 24-hour clock from a 12-hour one without the morning's question of
/// whether the hour has a leading zero.
private let fridayEvening = moment("2027-01-15T21:00:00+01:00")
/// Two days before, from where the menu names Friday by its weekday.
private let wednesdayEvening = moment("2027-01-13T18:00:00+01:00")
/// Ten days before, from where the menu names Friday by its date.
private let tenDaysBefore = moment("2027-01-05T18:00:00+01:00")
/// In the year before, from where the date needs its year.
private let newYearsEve = moment("2026-12-31T18:00:00+01:00")

/// The locale for bradipo's words on a Mac whose own locale is `identifier`, with the English that the app's bundle
/// offers.
private func interface(_ identifier: String) -> Locale {
    .interface(current: Locale(identifier: identifier), localization: "en")
}

/// How the menu says when `fridayMorning` comes, seen from `date`, in Rome wherever the tests run.
private func whenFriday(from date: Date, in locale: Locale) -> DayAndTime {
    DayAndTime(of: fridayMorning, from: date, in: rome, locale: locale)
}

@Test func aGermanRegionGetsEnglishNamesInItsOwnOrderAndClock() {
    let locale = interface("de_DE")
    // Not "Freitag".
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == "Friday")
    // English as written in Germany puts the day first, with the full stop of German dates, as in "15. Januar".
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "15. January")
    #expect(whenFriday(from: newYearsEve, in: locale).day == "15. January 2027")
    // The 24-hour clock, with no leading zero for the hour.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
    // The Days row's calendar has the person's own locale, so it names the days in German. Its names start from
    // Sunday, so Monday's is at index 1.
    var german = rome
    german.locale = Locale(identifier: "de_DE")
    #expect(german.shortStandaloneWeekdaySymbols[1] == "Mo")
    #expect(german.weekdayNames(in: locale).short[1] == "Mon")
    // What VoiceOver calls the checkbox, which in German is "Montag".
    #expect(german.weekdayNames(in: locale).full[1] == "Monday")
}

@Test func anItalianRegionKeepsItsClock() {
    let locale = interface("it_IT")
    // Not "venerdì" or "15 gennaio".
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == "Friday")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "15 January")
    // English on its own, without the region, would write "9:00 AM", as in the US.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
    var italian = rome
    italian.locale = Locale(identifier: "it_IT")
    #expect(italian.shortStandaloneWeekdaySymbols[1] == "lun")
    #expect(italian.weekdayNames(in: locale).short[1] == "Mon")
}

@Test func englishInTheUSStaysAsItIs() {
    let locale = interface("en_US")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == "Friday")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
    #expect(whenFriday(from: newYearsEve, in: locale).day == "January 15, 2027")
    // A narrow space that doesn't break keeps "AM" on the line of the time.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00\u{202F}AM")
}

@Test func anotherVariantOfEnglishKeepsItsOwnWords() {
    // Australian English writes "am" in lower case. Swapped for the bundle's "en", the language would write "AM".
    let locale = interface("en_AU")
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00\u{202F}am")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "15 January")
}

@Test func aRegionWithoutAnEnglishOrderOfItsOwnStillHasItsClock() {
    let locale = interface("ja_JP")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == "Friday")
    // English has no date order for Japan, so the month comes first, as in the US. Japanese writes "1月15日".
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
    // The 24-hour clock of Japan, where English in the US has "9:00 AM".
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
}

@Test func theWordsAroundATimeAreInEnglishToo() {
    // In Korean, "오전 9:00", with the word for the morning first.
    #expect(whenFriday(from: wednesdayEvening, in: interface("ko_KR")).time == "9:00\u{202F}AM")
}

@Test func aRegionWithANumberForANameKeepsItsConventions() {
    // Latin America is region 419, where Spanish has a 12-hour clock. Written as a region of its own, apart from the
    // language, it came out as "rg=419zzzz", which formats can't read: the time was empty and the date "January15".
    let locale = interface("es_419")
    #expect(whenFriday(from: tenDaysBefore, in: locale).time == "9:00\u{202F}AM")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
}

// On macOS 27.0, which CI runs, this time comes out as "9:00 PM". bradipo needs macOS 27.2.1, where it's "21:00".
@Test(.enabled(if: ProcessInfo.processInfo.isOperatingSystemAtLeast(
    OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1))))
func aClockThatComesFromTheLanguageCarriesOver() {
    // French in Canada has a 24-hour clock, where English there has "9:00 PM".
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: interface("fr_CA")).time == "21:00")
}

@Test func aRegionChosenApartFromTheLanguageDecides() {
    // German, with the United States chosen as the region in System Settings.
    let locale = interface("de_DE@rg=uszzzz")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
    #expect(whenFriday(from: tenDaysBefore, in: locale).time == "9:00\u{202F}AM")
}

@Test func aLanguageWithoutARegionKeepsItsClock() {
    // English with no region would take the 12-hour clock of the US: "9:00 PM".
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: interface("de")).time == "21:00")
}

@Test func aClockChosenInSystemSettingsCarriesOver() {
    // A 12- or 24-hour clock chosen in System Settings reaches the components of `Locale.current` as its
    // `hourCycle`, and the new locale writes it as a keyword. Tests can't make that choice, so this starts from the
    // keyword, which an identifier can carry too. Germany's own clock has 24 hours.
    let locale = interface("de_DE@hours=h12")
    #expect(whenFriday(from: tenDaysBefore, in: locale).time == "9:00\u{202F}AM")
    // The region's order of day and month still holds.
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "15. January")
}
