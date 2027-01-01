import Foundation

extension Locale {
    /// The key in `UserDefaults` of the identifier of the person's own language and region, which System Settings
    /// keeps for every app.
    private static let ownLocaleKey = "AppleLocale"

    /// The language of bradipo's text, picked once, at launch. After a change of language in System Settings, text
    /// looked up from then on would otherwise come in the new one, in the layout direction of the old one, and beside
    /// a menu that keeps the words it first opened with. Outside the app, as in the tests, the main bundle lists no
    /// languages, and English is what it offers.
    private static let appLocalization = localization(from: Bundle.main.localizations, for: preferredLanguages)

    /// The locale for bradipo's own text, and for words that it writes into the text, such as the names of days and
    /// months, or a length that VoiceOver reads. Its language picks the strings table that the text comes from (see
    /// `String(bradipo:locale:)`).
    ///
    /// The language is the one that macOS picks for the app among those its Info.plist lists, which are the languages
    /// of the strings tables: one chosen for bradipo alone in System Settings, or else the first of them among the
    /// person's languages, or else English, except for Punjabi in Arabic letters (see `localization(from:for:)`).
    /// macOS gives `Locale.current` that language too, but the text is in it whatever `Locale.current` says, so a
    /// date in another language can't make the menu read "Back Freitag at 9:00".
    /// The person's own language and region come from "AppleLocale", where System Settings keeps them for every app.
    /// The region and the clock are worked out again at each use, so they follow changes to those settings, while the
    /// language stays the one picked at launch.
    public static var interface: Locale {
        interface(forDates: false)
    }

    /// Dates in the menu use the app's language with the Mac's regional date and time conventions.
    public static var interfaceDates: Locale { interface(forDates: true) }

    private static func interface(forDates: Bool) -> Locale {
        interface(current: .current, own: UserDefaults.standard.string(forKey: ownLocaleKey),
                  localization: appLocalization, forDates: forDates)
    }

    /// The one of `localizations` that macOS picks for someone whose languages are `languages`, in their order, or
    /// else English.
    ///
    /// macOS would also pick Punjabi, which bradipo has in Gurmukhi, for someone who reads it in Arabic letters, who
    /// may not read Gurmukhi. So their Punjabi doesn't count, and their next language does. Only an entry that names
    /// the script is theirs, such as "pa-Aran-PK": macOS writes Gurmukhi in Pakistan as "pa-PK", although the region
    /// alone implies Arabic letters.
    public static func localization(from localizations: [String], for languages: [String]) -> String {
        let readable = languages.filter {
            let language = Language.Components(identifier: $0)
            return language.languageCode != .punjabi || language.script != .arabic && language.script != "Aran"
        }
        return Bundle.preferredLocalizations(from: localizations, forPreferences: readable).first ?? "en"
    }

    /// The person's own locale: their language and region, with the 12- or 24-hour clock that they chose in System
    /// Settings, if they chose one. It's for the controls that show or take times and numbers, such as the time
    /// pickers and the count of short breaks in Settings, so that they keep the person's conventions while the text
    /// around them is in bradipo's language. macOS gives `Locale.current` bradipo's language in the person's region,
    /// whose conventions can be another language's. Choosing English for bradipo on a French Canadian Mac gives it
    /// "en_CA", whose 12-hour clock shows 21:00 as "9:00 PM". On a Greek Mac in Cyprus, "en_CY" groups thousands
    /// with a comma, so that "1.000", one thousand in Greek, would read as 1. This is worked out again at each use,
    /// so it follows changes to those settings.
    public static var own: Locale {
        own(current: .current, own: UserDefaults.standard.string(forKey: ownLocaleKey))
    }

    /// `current` in the language of `localization`. Text uses the translation's region when it names one.
    /// With `forDates`, dates keep the Mac's regional order of day and month where that
    /// language has a form for the region, such as "15. January" for English in Germany, and take the language's own
    /// order where it has none, as English in Japan does. The 12- or 24-hour clock is always the person's own,
    /// whether it comes from the region, from the person's language, or from System Settings.
    ///
    /// `own` is the identifier of the person's own language and region, such as "fr_CA". An app that lists its
    /// languages, as bradipo does, gets `current` in its own language instead, with the clock that language has in
    /// the region: "en_CA" has 12 hours, where French in Canada has 24. Without `own`, `current` is taken to be in the
    /// person's language, as it is outside the app.
    public static func interface(current: Locale, own: String? = nil, localization: String,
                                 forDates: Bool = false) -> Locale {
        let current = Locale.own(current: current, own: own)
        let selected = Language(identifier: localization)
        // A regional translation such as pt-PT must select that table even on a Mac in Brazil. Dates still use
        // the person's region. A language-only table such as en allows any regional variant.
        var language = Language.Components(identifier: localization)
        let tableRegion = forDates ? nil : language.region
        // In the language, as in "en_DE", the region brings the form that English has for it. Set on its own, the
        // region would be written as a keyword, as in "rg=dezzzz", which can't hold a number such as Latin America's
        // 419: dates would then lose their spaces, and times would be empty.
        language.region = tableRegion ?? current.region
        var components = Components(locale: current)
        // A region can bring another script than the text's: Serbian is in Latin letters in Montenegro, and Punjabi in
        // Arabic ones in Pakistan, which would also turn the layout right to left. Naming the script isn't enough, as
        // the days' names and VoiceOver's lengths would still come in the region's. So the language goes without its
        // region there, and without one chosen apart from it, which would bring Pakistan's digits.
        func keepsScript(in region: Region?) -> Bool {
            var regional = language
            regional.region = region
            return Language(components: regional).script == selected.script
        }
        if !keepsScript(in: language.region) {
            language.region = nil
            components.region = nil
        } else if current.language.languageCode == selected.languageCode, current.language.script == selected.script,
                  tableRegion == nil || current.language.region == tableRegion,
                  keepsScript(in: current.language.region) {
            // Someone who reads that language already keeps their own variant of it, such as "9:00 am" in Australian
            // English. A per-app choice of Traditional Chinese still takes effect on a Simplified Chinese Mac. The
            // region of their language can differ from the one they chose, as in "sr-Cyrl_ME@rg=rszzzz".
            return current
        }
        components.languageComponents = language
        // English in Canada has a 12-hour clock where French there has a 24-hour one, and a locale without a region,
        // such as "de", would get the 12-hour clock of English in the US.
        components.hourCycle = current.hourCycle
        return Locale(components: components)
    }

    /// `current` in the language of `own`, as the person's own locale. `own` is the identifier of the person's own
    /// language and region, such as "fr_CA". Without it, or when it names no language, `current` is taken to be the
    /// person's own locale. A clock that the person chose in System Settings is in the components of `current`, which
    /// have no hour cycle otherwise, so it carries over, and without such a choice, the person's language in the
    /// region brings its own clock.
    public static func own(current: Locale, own: String?) -> Locale {
        guard let own else { return current }
        let language = Components(identifier: own).languageComponents
        // A blank identifier, or one with only a region, such as "_IT", says nothing of the person's language. A
        // blank one would make a locale with the 12-hour clock of English in the US, which shows 21:00 as "9:00 PM".
        guard language.languageCode != nil else { return current }
        // Where macOS gave the app the person's own language, `current` is their locale already.
        let ownLanguage = Language(identifier: own)
        if ownLanguage.languageCode == current.language.languageCode, ownLanguage.script == current.language.script {
            return current
        }
        var components = Components(locale: current)
        components.languageComponents = language
        return Locale(components: components)
    }
}

extension Calendar {
    /// The names of the days of the week, from Sunday, in the language of `locale` rather than this calendar's own:
    /// in full, or the short ones, as in "Mon", with `short`. `context` is where they go: a language can write a name
    /// that starts a row of a list with a capital, as Italian has "Lunedì", but not one in the middle of a sentence,
    /// as in "Aggiungi orari per lunedì".
    public func weekdayNames(in locale: Locale = .interface, context: Formatter.Context = .middleOfSentence,
                             short: Bool = false) -> [String] {
        var calendar = self
        calendar.locale = locale
        let formatter = DateFormatter()
        // Setting the locale resets the calendar, so the calendar comes after it.
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.formattingContext = context
        return short ? formatter.shortStandaloneWeekdaySymbols : formatter.standaloneWeekdaySymbols
    }

    /// The days of the week from 1 for Sunday, in the order weeks start in the person's region, as Settings lists
    /// them.
    public var weekdaysInOrder: [Int] { (0..<7).map { (firstWeekday - 1 + $0) % 7 + 1 } }

    /// The first day in that order that has hours in `week`. Nil for a week of days off.
    public func firstDayWithHours(in week: WorkingHours) -> Int? {
        weekdaysInOrder.first { !week[weekday: $0].isEmpty }
    }
}
