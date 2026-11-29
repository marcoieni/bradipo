import Foundation

extension Locale {
    /// The locale for words that bradipo writes into its own English text, such as the names of days and months, or
    /// a length that VoiceOver reads.
    ///
    /// `Locale.current` follows the language set in System Settings, so a date formatted with it could make the menu
    /// read "Back Freitag at 9:00". This is worked out again at each use, so it follows changes to those settings.
    public static var interface: Locale {
        // With no localizations of its own, the app's bundle offers English, whatever languages the person reads.
        interface(current: .current, localization: Bundle.main.preferredLocalizations.first ?? "en")
    }

    /// `current` in the language of `localization`. Dates keep the region's order of day and month where that
    /// language has a form for the region, such as "15. January" for English in Germany, and take the language's own
    /// order where it has none, as English in Japan does. The clock and the first day of the week are always the
    /// person's own, whether they come from the region, from the person's language, or from System Settings.
    public static func interface(current: Locale, localization: String) -> Locale {
        var language = Language.Components(identifier: localization)
        // Someone who reads that language already keeps their own variant of it, such as "9:00 am" in Australian
        // English.
        guard current.language.languageCode != language.languageCode else { return current }
        // In the language, as in "en_DE", the region brings the form that English has for it. Set on its own, the
        // region would be written as a keyword, as in "rg=dezzzz", which can't hold a number such as Latin America's
        // 419: dates would then lose their spaces, and times would be empty.
        language.region = current.region
        var components = Components(locale: current)
        components.languageComponents = language
        // English in Canada has a 12-hour clock where French there has a 24-hour one, and a locale without a region,
        // such as "de", would get the conventions of English in the US.
        components.hourCycle = current.hourCycle
        components.firstDayOfWeek = current.firstDayOfWeek
        return Locale(components: components)
    }
}

extension Calendar {
    /// The names of the days of the week, from Sunday, in the language of `locale` rather than this calendar's own:
    /// short ones, as for a checkbox, and full ones, as VoiceOver reads them.
    public func weekdayNames(in locale: Locale = .interface) -> (short: [String], full: [String]) {
        var calendar = self
        calendar.locale = locale
        return (calendar.shortStandaloneWeekdaySymbols, calendar.standaloneWeekdaySymbols)
    }
}
