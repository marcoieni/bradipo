import Foundation

extension String {
    /// bradipo's own text, `english` in the language of `locale`, from the strings table in BradipoCore's resources.
    /// The app looks its words up here too, so each language has all of bradipo's text in one table, which the tests
    /// can check.
    ///
    /// The table is the one for the language of `locale`, rather than one that the bundle picks by itself, so that
    /// the words around a date and the date itself are in the same language, which `Locale.interface` chooses. A
    /// language without a table has the English one. A resource picks its table by its locale, where
    /// `String(localized:bundle:locale:)` would take the table for the process's language, and the locale only for
    /// the arguments.
    public init(bradipo english: LocalizationValue, locale: Locale = .interface) {
        self.init(bradipo: LocalizedStringResource(english, locale: locale, bundle: .atURL(Bundle.module.bundleURL)))
    }

    /// bradipo's own text for text whose English is the same as other text's, but which another language can say
    /// differently, such as "Back Monday at 9:00" and "Back 7 December at 9:00", where Italian puts "il" before the
    /// date. `key` tells the two apart in the strings table.
    public init(bradipo key: StaticString, english: LocalizationValue, locale: Locale = .interface) {
        self.init(bradipo: LocalizedStringResource(key, defaultValue: english, locale: locale,
                                                   bundle: .atURL(Bundle.module.bundleURL)))
    }

    private init(bradipo resource: LocalizedStringResource) {
        // Text whose key isn't in the English table, such as one with a typo, or new text that the table doesn't have
        // yet, would read in English in every language. Only a debug build, such as the tests', checks, as `assert`
        // doesn't run in a release.
        assert((Bundle.module.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:))?
                    .localizedString(forKey: resource.key, value: "\u{0}", table: nil) ?? "\u{0}") != "\u{0}",
               "No string in en.lproj has the key \"\(resource.key)\"")
        self.init(localized: resource)
    }
}

extension String.LocalizationValue.StringInterpolation {
    /// A whole number in bradipo's text, such as a count of short breaks, written in Western digits without grouping,
    /// as in "1000", the way bradipo has always written it. An `Int` would be written in the digits and grouping of
    /// the locale that the text is looked up in, such as "١٬٠٠٠" or "1,000". An `NSDecimalNumber` is written as it is,
    /// and a stringsdict can still pick the form for its count, as one whose `NSStringFormatValueTypeKey` is "@".
    public mutating func appendInterpolation(number: Int) {
        appendInterpolation(NSDecimalNumber(value: number))
    }
}
