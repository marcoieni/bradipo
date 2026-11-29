import BradipoCore
import Foundation
import Testing

/// Friday 15 January 2027, at 9:00 in Rome.
private let fridayMorning = moment("2027-01-15T09:00:00+01:00")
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
    #expect(locale.firstDayOfWeek == .monday)
    // The names start from Sunday, so Monday's checkbox is the second. In German, it reads "Mo", and VoiceOver
    // calls it "Montag".
    #expect(rome.weekdayNames(in: locale).short[1] == "Mon")
    #expect(rome.weekdayNames(in: locale).full[1] == "Monday")
}

@Test func anItalianRegionKeepsItsClockAndWeek() {
    let locale = interface("it_IT")
    // Not "venerdì" or "15 gennaio".
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == "Friday")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "15 January")
    // English on its own, without the region, would write "9:00 AM" and start weeks on Sunday, as in the US.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
    #expect(locale.firstDayOfWeek == .monday)
    // In Italian, "lun".
    #expect(rome.weekdayNames(in: locale).short[1] == "Mon")
}

@Test func englishInTheUSStaysAsItIs() {
    let locale = interface("en_US")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == "Friday")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
    #expect(whenFriday(from: newYearsEve, in: locale).day == "January 15, 2027")
    // A narrow space that doesn't break keeps "AM" on the line of the time.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00\u{202F}AM")
    #expect(locale.firstDayOfWeek == .sunday)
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
    // Latin America is region 419, where Spanish has a 12-hour clock and weeks that start on Monday. Written as a
    // region of its own, apart from the language, it came out as "rg=419zzzz", which formats can't read: the time
    // was empty and the date "January15".
    let locale = interface("es_419")
    #expect(whenFriday(from: tenDaysBefore, in: locale).time == "9:00\u{202F}AM")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
    #expect(locale.firstDayOfWeek == .monday)
}

@Test func aClockThatComesFromTheLanguageCarriesOver() {
    // French in Canada has a 24-hour clock, where English there has "9:00 AM". English with a clock that isn't its
    // region's writes the hour with two digits, as it does on a Mac set to 24-hour time.
    #expect(whenFriday(from: wednesdayEvening, in: interface("fr_CA")).time == "09:00")
}

@Test func aRegionChosenApartFromTheLanguageDecides() {
    // German, with the United States chosen as the region in System Settings.
    let locale = interface("de_DE@rg=uszzzz")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "January 15")
    #expect(whenFriday(from: tenDaysBefore, in: locale).time == "9:00\u{202F}AM")
    #expect(locale.firstDayOfWeek == .sunday)
}

@Test func aLanguageWithoutARegionKeepsItsClockAndWeek() {
    // English with no region would take the conventions of the US: "9:00 AM", and weeks that start on Sunday. As in
    // Canada, the 24-hour clock writes the hour with two digits.
    let locale = interface("de")
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "09:00")
    #expect(locale.firstDayOfWeek == .monday)
}

@Test func aWeekAndClockChosenInSystemSettingsCarryOver() {
    // A first day of the week or a clock chosen in System Settings reaches the components of `Locale.current` as its
    // `firstDayOfWeek` and `hourCycle`, and the new locale writes them as keywords. Tests can't set those choices, so
    // this starts from the keywords, which an identifier can carry too. Germany's own weeks start on Monday, and its
    // clock has 24 hours.
    let locale = interface("de_DE@fw=sun;hours=h12")
    #expect(locale.firstDayOfWeek == .sunday)
    #expect(whenFriday(from: tenDaysBefore, in: locale).time == "9:00\u{202F}AM")
    // The region's order of day and month still holds.
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == "15. January")
}
