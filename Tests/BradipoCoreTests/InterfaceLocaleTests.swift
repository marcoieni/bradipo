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
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("Friday"))
    // English as written in Germany puts the day first, with the full stop of German dates, as in "15. Januar".
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("15. January"))
    #expect(whenFriday(from: newYearsEve, in: locale).day == .date("15. January 2027"))
    // The 24-hour clock, with no leading zero for the hour.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
    // A calendar in German names the days in German, but the day rows in Working Hours take their names in the
    // language of bradipo's text. The names start from Sunday, so Monday's is at index 1.
    var german = rome
    german.locale = Locale(identifier: "de_DE")
    #expect(german.standaloneWeekdaySymbols[1] == "Montag")
    #expect(german.weekdayNames(in: locale)[1] == "Monday")
}

@Test func anItalianRegionKeepsItsClock() {
    let locale = interface("it_IT")
    // Not "venerdì" or "15 gennaio".
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("Friday"))
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("15 January"))
    // English on its own, without the region, would write "9:00 AM", as in the US.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
    var italian = rome
    italian.locale = Locale(identifier: "it_IT")
    #expect(italian.standaloneWeekdaySymbols[1] == "lunedì")
    #expect(italian.weekdayNames(in: locale)[1] == "Monday")
}

@Test func englishInTheUSStaysAsItIs() {
    let locale = interface("en_US")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("Friday"))
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("January 15"))
    #expect(whenFriday(from: newYearsEve, in: locale).day == .date("January 15, 2027"))
    // A narrow space that doesn't break keeps "AM" on the line of the time.
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00\u{202F}AM")
}

@Test func anotherVariantOfEnglishKeepsItsOwnWords() {
    // Australian English writes "am" in lower case. Swapped for the bundle's "en", the language would write "AM".
    let locale = interface("en_AU")
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00\u{202F}am")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("15 January"))
}

@Test func aRegionWithoutAnEnglishOrderOfItsOwnStillHasItsClock() {
    let locale = interface("ja_JP")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("Friday"))
    // English has no date order for Japan, so the month comes first, as in the US. Japanese writes "1月15日".
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("January 15"))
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
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("January 15"))
}

// On macOS 27.0, which CI runs, this time comes out as "9:00 PM". On macOS 27.2.1 it comes out as "21:00".
@Test(.enabled(if: ProcessInfo.processInfo.isOperatingSystemAtLeast(
    OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1))))
func aClockThatComesFromTheLanguageCarriesOver() {
    // French in Canada has a 24-hour clock, where English there has "9:00 PM".
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: interface("fr_CA")).time == "21:00")
}

@Test func aRegionChosenApartFromTheLanguageDecides() {
    // German, with the United States chosen as the region in System Settings.
    let locale = interface("de_DE@rg=uszzzz")
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("January 15"))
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
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("15. January"))
}

@Test func anItalianReaderGetsItalianNames() {
    // Someone who reads bradipo in Italian, in Italy, where Locale.current has Italian already.
    let locale = Locale.interface(current: Locale(identifier: "it_IT"), localization: "it")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("venerdì"))
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("15 gennaio"))
    #expect(whenFriday(from: newYearsEve, in: locale).day == .date("15 gennaio 2027"))
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00")
    // A day's name is in lower case in a sentence, and starts with a capital as the title of its row in Settings.
    #expect(rome.weekdayNames(in: locale)[1] == "lunedì")
    #expect(rome.weekdayNames(in: locale, context: .listItem)[1] == "Lunedì")
}

@Test func theAppsChineseScriptCanDifferFromTheMacs() {
    // macOS gives the process the app's language. The person's region alone can imply the other Chinese script.
    let current = Locale(identifier: "zh-Hant-CN@hours=h12")
    let own = Locale.own(current: current, own: "zh_CN")
    #expect(own.language.script == "Hans")
    #expect(own.hourCycle == .oneToTwelve)

    let app = Locale.interface(current: current, own: "zh_CN", localization: "zh-Hant")
    #expect(app.region == own.region)
    #expect(app.hourCycle == own.hourCycle)
    #expect(String(bradipo: "Settings", locale: app) == "設定")

    let simplified = Locale.interface(current: Locale(identifier: "zh_TW"), localization: "zh-Hans")
    #expect(String(bradipo: "Settings", locale: simplified) == "设置")
}

@Test func thePortugueseTableFollowsTheAppLanguageAcrossRegions() {
    let brazil = Locale(identifier: "pt_BR")
    let portugal = Locale(identifier: "pt_PT")
    let european = Locale.interface(current: brazil, localization: "pt-PT")
    let brazilian = Locale.interface(current: portugal, localization: "pt-BR")
    #expect(String(bradipo: "Settings", locale: european) == "Definições")
    #expect(String(bradipo: "Settings", locale: brazilian) == "Ajustes")

    // Dates on a Brazilian Mac keep the same conventions even with the European translation selected.
    let dates = Locale.interface(current: brazil, localization: "pt-PT", forDates: true)
    #expect(dates == brazil)
}

/// A locale that names its script, as `Locale.current` does on a Mac set to "sr-Cyrl_ME", where one made from that
/// identifier would lose it. `region` is the one chosen apart from the language, if any.
private func locale(_ code: Locale.LanguageCode, _ script: Locale.Script, _ languageRegion: Locale.Region,
                    region: Locale.Region? = nil) -> Locale {
    var components = Locale.Components(languageCode: code, script: script, languageRegion: languageRegion)
    components.region = region
    return Locale(components: components)
}

@Test(arguments: [false, true])
func wordsKeepTheScriptOfTheTextWhereTheRegionHasAnother(forDates: Bool) {
    // Serbian in Montenegro is in Latin letters by default, so Monday would be "ponedeljak" among Cyrillic words.
    let montenegro = ["en_ME", "sr_ME", "sr-Latn_ME", "en_US@rg=mezzzz"].map(Locale.init(identifier:))
        + [locale(.serbian, .cyrillic, .montenegro), locale(.serbian, .cyrillic, .montenegro, region: .serbia)]
    for current in montenegro {
        let serbian = Locale.interface(current: current, localization: "sr", forDates: forDates)
        #expect(String(bradipo: "Settings", locale: serbian) == "Подешавања", "\(current)")
        #expect(whenFriday(from: wednesdayEvening, in: serbian).day == .weekday("петак"), "\(current)")
        #expect(rome.weekdayNames(in: serbian)[1] == "понедељак", "\(current)")
        #expect(rome.weekdayNames(in: serbian, short: true)[1] == "пон", "\(current)")
        #expect(BreakTimer.spoken(seconds: 287, locale: serbian) == "4 минута и 47 секунди", "\(current)")
    }
    // Punjabi in Pakistan is in Arabic letters, which would also turn the app's layout right to left.
    let pakistan = ["en_PK", "ur_PK", "pa_PK", "pa-Aran_PK", "pa_IN@rg=pkzzzz"].map(Locale.init(identifier:))
        + [locale(.punjabi, .gurmukhi, .pakistan), locale(.punjabi, .gurmukhi, .pakistan, region: .india)]
    for current in pakistan {
        let punjabi = Locale.interface(current: current, localization: "pa", forDates: forDates)
        #expect(String(bradipo: "Settings", locale: punjabi) == "ਸੈਟਿੰਗਾਂ", "\(current)")
        #expect(punjabi.language.characterDirection == .leftToRight, "\(current)")
        #expect(whenFriday(from: wednesdayEvening, in: punjabi).day == .weekday("ਸ਼ੁੱਕਰਵਾਰ"), "\(current)")
        #expect(rome.weekdayNames(in: punjabi)[1] == "ਸੋਮਵਾਰ", "\(current)")
        #expect(rome.weekdayNames(in: punjabi, short: true)[1] == "ਸੋਮ", "\(current)")
        #expect(BreakTimer.spoken(seconds: 287, locale: punjabi) == "4 ਮਿੰਟ, 47 ਸਕਿੰਟ", "\(current)")
    }
}

@Test func theClockStaysWhereTheLanguageGoesWithoutItsRegion() {
    // Montenegro has a 24-hour clock, which the person can change in System Settings.
    for (current, time) in [("en_ME", "21:00"), ("en_ME@hours=h12", "9:00\u{202F}PM")] {
        let serbian = Locale.interface(current: Locale(identifier: current), localization: "sr", forDates: true)
        #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: serbian).time == time)
    }
}

@Test func punjabiInArabicLettersLeavesTheChoiceToTheNextLanguage() {
    func picked(_ languages: String...) -> String {
        Locale.localization(from: ["ar", "en", "it", "pa", "sr", "ur", "zh-Hans", "zh-Hant"], for: languages)
    }
    // macOS matches "pa-Aran-PK" with "pa", whose Gurmukhi the person may not read.
    #expect(picked("pa-Aran-PK", "ur-PK") == "ur")
    #expect(picked("pa-Arab-PK", "ur-PK") == "ur")
    #expect(picked("pa-Aran-PK", "en-PK", "ur-PK") == "en")
    #expect(picked("pa-Aran-PK") == "en")
    // Gurmukhi, which macOS writes as "pa-PK" in Pakistan, and Punjabi chosen for bradipo alone, which comes first.
    #expect(picked("pa-IN", "en-IN") == "pa")
    #expect(picked("pa-PK", "ur-PK") == "pa")
    #expect(picked("pa", "pa-Aran-PK", "ur-PK") == "pa")
    // Other languages are picked as macOS does, by their script too.
    #expect(picked("it-IT", "en-US") == "it")
    #expect(picked("zh-Hant-HK", "en-HK") == "zh-Hant")
    #expect(picked("sr-Latn-RS", "it-RS") == "it")
    #expect(picked("tlh") == "en")
}

@Test func aMacInLatinSerbianCanHaveTheAppInCyrillic() {
    // Someone who reads Serbian in Latin letters gets English unless they choose Serbian for bradipo. Then macOS gives
    // it "sr_RS", and the dates are in Cyrillic as the text is, while the controls keep the person's own script.
    let current = Locale(identifier: "sr_RS")
    let locale = Locale.interface(current: current, own: "sr-Latn_RS", localization: "sr", forDates: true)
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("петак"))
    #expect(Locale.own(current: current, own: "sr-Latn_RS").language.script == "Latn")
}

@Test func anItalianReaderElsewhereGetsItalianNamesInTheirRegionsClock() {
    // Italian in the US, as when bradipo is chosen to be Italian on a Mac set to English in the US.
    let locale = Locale.interface(current: Locale(identifier: "en_US"), localization: "it")
    #expect(whenFriday(from: wednesdayEvening, in: locale).day == .weekday("venerdì"))
    #expect(whenFriday(from: wednesdayEvening, in: locale).time == "9:00\u{202F}AM")
}

// French in Canada has the 12-hour clock on macOS 27.0, as in aClockThatComesFromTheLanguageCarriesOver.
@Test(.enabled(if: ProcessInfo.processInfo.isOperatingSystemAtLeast(
    OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1))))
func theClockOfThePersonsLanguageOutlastsTheAppsLanguage() {
    // Someone who reads French in Canada and chooses English for bradipo gets "en_CA" from macOS as
    // `Locale.current`. English in Canada would have "9:00 PM".
    let english = Locale.interface(current: Locale(identifier: "en_CA"), own: "fr_CA", localization: "en")
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: english).time == "21:00")
    #expect(whenFriday(from: wednesdayEvening, in: english).day == .weekday("Friday"))
    // With Italian chosen for bradipo alone, macOS gives it "it_CA", which has the 12-hour clock too.
    let italian = Locale.interface(current: Locale(identifier: "it_CA"), own: "fr_CA", localization: "it")
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: italian).time == "21:00")
    #expect(whenFriday(from: wednesdayEvening, in: italian).day == .weekday("venerdì"))
}

@Test func aClockChosenInSystemSettingsOutlastsTheAppsLanguage() {
    // French in Canada has the 24-hour clock, but this person chose the 12-hour one, which macOS puts in
    // `Locale.current`, as the keyword does here.
    let locale = Locale.interface(current: Locale(identifier: "en_CA@hours=h12"), own: "fr_CA", localization: "en")
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: locale).time == "9:00\u{202F}PM")
}

@Test func aRegionChosenApartFromThePersonsLanguageOutlastsTheAppsLanguage() {
    // Someone who reads French in Canada, with Germany chosen as the region in System Settings. "AppleLocale" writes
    // a region that isn't the language's own as a keyword, and macOS gives the app the same keyword, in English.
    let current = Locale(identifier: "en_CA@rg=dezzzz")
    let locale = Locale.interface(current: current, own: "fr_CA@rg=dezzzz", localization: "en")
    // English in Canada would write "January 15", and show 21:00 as "9:00 PM".
    #expect(whenFriday(from: tenDaysBefore, in: locale).day == .date("15. January"))
    #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: locale).time == "21:00")
    // The controls have the person's French, with Germany as the region.
    let own = Locale.own(current: current, own: "fr_CA@rg=dezzzz")
    #expect(own.language.languageCode == "fr")
    #expect(own.region == "DE")
}

@Test func someoneWhoReadsTheAppsLanguageKeepsTheirOwnLocale() {
    // macOS gave the app their language, so `Locale.current` is theirs already, with all their settings.
    let current = Locale(identifier: "it_IT")
    #expect(Locale.interface(current: current, own: "it_IT", localization: "it") == current)
}

@Test func anAppleLocaleWithoutALanguageCountsAsNone() {
    // Without "AppleLocale", `Locale.current` is taken to be the person's own locale. A blank one, or one with
    // only a region, says nothing of their language either. A blank one taken as a locale would have the 12-hour
    // clock of English in the US, and show 21:00 in Italy as "9:00 PM".
    let current = Locale(identifier: "it_IT")
    for own in [nil, "", "_IT"] {
        #expect(Locale.own(current: current, own: own) == current, "\(own ?? "nil")")
        let locale = Locale.interface(current: current, own: own, localization: "en")
        #expect(DayAndTime(of: fridayEvening, from: wednesdayEvening, in: rome, locale: locale).time == "21:00",
                "\(own ?? "nil")")
    }
}

// French in Canada has the 12-hour clock on macOS 27.0, as in aClockThatComesFromTheLanguageCarriesOver.
@Test(.enabled(if: ProcessInfo.processInfo.isOperatingSystemAtLeast(
    OperatingSystemVersion(majorVersion: 27, minorVersion: 2, patchVersion: 1))))
func theControlsKeepTheClockOfThePersonsLanguage() {
    // With English chosen for bradipo on a French Canadian Mac, "en_CA" would show 21:00 in the time pickers as
    // "9:00 PM", where the menu says "21:00".
    #expect(Locale.own(current: Locale(identifier: "en_CA"), own: "fr_CA").hourCycle == .zeroToTwentyThree)
}

@Test func theControlsReadNumbersAsThePersonWritesThem() throws {
    // Someone who reads Greek in Cyprus gets "en_CY" from macOS, which groups thousands with a comma, so the count of
    // short breaks would take "1.000", one thousand in Greek, as 1.
    let locale = Locale.own(current: Locale(identifier: "en_CY"), own: "el_CY")
    #expect(locale.groupingSeparator == ".")
    #expect(try Int("1.000", format: .number.locale(locale)) == 1000)
}

@Test func englishNamesAreTheSameInARowAndInASentence() {
    #expect(rome.weekdayNames(in: interface("de_DE"), context: .listItem)[1] == "Monday")
    #expect(rome.weekdayNames(in: interface("de_DE"))[1] == "Monday")
}

@Test func theFirstDayWithHoursIsTheFirstInTheOrderWeeksStartIn() {
    // Hours on Sunday and Wednesday only.
    let block = WorkingHours.Block(start: 9 * 60, end: 17 * 60)
    let week = WorkingHours([1: [block], 4: [block]])
    // Where weeks start on Sunday, as in the US, Sunday's row is the first.
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 1
    #expect(calendar.firstDayWithHours(in: week) == 1)
    // Where they start on Monday, as in Italy, Sunday's row is the last, which leaves Wednesday's first.
    calendar.firstWeekday = 2
    #expect(calendar.weekdaysInOrder == [2, 3, 4, 5, 6, 7, 1])
    #expect(calendar.firstDayWithHours(in: week) == 4)
}
