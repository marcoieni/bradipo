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

    /// `current` in the language of `localization`, keeping the conventions of its region: the order of day and
    /// month, the 12- or 24-hour clock and the first day of the week. A clock or a first day chosen in System Settings
    /// is in the components of `current` too, and goes on as a keyword such as `fw=sun`.
    public static func interface(current: Locale, localization: String) -> Locale {
        let language = Language.Components(identifier: localization)
        // Someone who reads that language already keeps their own variant of it, such as "9:00 am" in Australian
        // English.
        guard current.language.languageCode != language.languageCode else { return current }
        var components = Components(locale: current)
        components.languageComponents = language
        // The region is usually part of the language, as in "de_DE", so the new language alone would bring the
        // conventions of English in the US: a 12-hour clock, and weeks that start on Sunday.
        components.region = current.region
        return Locale(components: components)
    }
}
