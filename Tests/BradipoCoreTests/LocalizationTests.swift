import BradipoCore
import Foundation
import Testing

/// The folder of the package, whose files the tests read as they're written.
private let package = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent()
/// The folder of the strings tables in the sources.
private let resources = package.appending(path: "Sources/BradipoCore/Resources")

/// The strings of a language's `Localizable.strings`, by key.
func strings(in language: String) throws -> [String: String] {
    let data = try Data(contentsOf: resources.appending(path: "\(language).lproj/Localizable.strings"))
    return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
}

/// The entries of a language's `Localizable.stringsdict`, by key.
func pluralStrings(in language: String) throws -> [String: [String: Any]] {
    let data = try Data(contentsOf: resources.appending(path: "\(language).lproj/Localizable.stringsdict"))
    return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: [String: Any]])
}

@Test func theEnglishOfEachStringIsItsKey() throws {
    // The code names a string by its English, so a string whose English strays from its key would show other words
    // than the code reads. A key can end in a note that tells it apart from another key with the same English.
    for (key, english) in try strings(in: "en") {
        let note = key.firstMatch(of: /\s\([a-z]+\)$/)
        #expect(english == note.map { String(key[..<$0.range.lowerBound]) } ?? key, "\(key)")
    }
}

@Test func theEnglishOfEachCountIsItsKey() throws {
    // The key is the English for any counts other than one, with the counts put in.
    for (key, entry) in try pluralStrings(in: "en") {
        let format = try #require(entry["NSStringLocalizedFormatKey"] as? String)
        var english = format
        for variable in format.matches(of: /%#@(\w+)@/) {
            let forms = try #require(entry[String(variable.1)] as? [String: String])
            english = english.replacingOccurrences(of: String(variable.0), with: forms["other"] ?? "")
        }
        #expect(format.contains("%#@"), "\(key)")
        #expect(english == key)
    }
}

// The lookup checks with `assert`, which only a debug build such as `swift test`'s runs.
#if DEBUG
@Test func textThatTheEnglishTableLacksStopsADebugBuild() async {
    // Text with a typo in its key, or new text that the table doesn't have yet, would read in English in every
    // language.
    await #expect(processExitsWith: .failure) {
        _ = String(bradipo: "Restart the timer")
    }
}
#endif

@Test func aLanguageWithoutItsOwnStringsReadsEnglish() {
    // Icelandic has no strings table, so its reader gets English words around Icelandic units of time.
    let icelandic = Locale(identifier: "is_IS")
    #expect(String(bradipo: "Restart Timer", locale: icelandic) == "Restart Timer")
    #expect(BreakTimer.spoken(seconds: 120, locale: icelandic) == "2 mínútur")
    #expect(DurationDraft.title(450, in: icelandic) == "7 min 30 sec")
}

@Test func numbersAreWrittenInWesternDigitsWithoutGrouping() {
    // As bradipo has always written them. Interpolated as an Int, a length would read "٢٠ sec" where numbers are
    // Arabic, and a count "1,000 short breaks" in British English.
    let arabic = Locale(identifier: "en_US@numbers=arab")
    #expect(DurationDraft.title(20, in: arabic) == "20 sec")
    #expect(DurationDraft.title(450, in: arabic) == "7 min 30 sec")
    #expect(String(bradipo: "\(number: 1000) short breaks until the long break", locale: Locale(identifier: "en_GB"))
        == "1000 short breaks until the long break")
    // A count still takes its form for one.
    #expect(String(bradipo: "Next cycle · \(number: 1) short breaks", locale: arabic) == "Next cycle · 1 short break")
}

/// The languages of the strings tables, by their folders, such as "it" for it.lproj.
func languages() throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: resources.path).filter { $0.hasSuffix(".lproj") }
        .map { String($0.dropLast(".lproj".count)) }
}

/// The languages that bradipo's English is translated into. The tests of the tables check each of them, so a new one
/// is checked as Italian is.
private func translations() throws -> [String] {
    try languages().filter { $0 != "en" }
}

/// The type of each argument that a format takes, by its position, such as [1: "@", 2: "@"], or nil where a "%" is
/// neither an argument nor "%%", a percent sign. A position such as "%2$@" puts an argument elsewhere in a sentence.
/// The code passes text and numbers as "%@", and an `Int` put in as it is would be "%lld", so another "%", such as
/// "% i" or "%s", would read an argument that the code doesn't pass, or show something else.
///
/// The arguments without a position are numbered from `first`. A form of a count takes the arguments of the whole
/// format, and numbers them from the count's position in it: in "Today: %#@breaks@ · %#@snoozed@", "%@" in a form of
/// snoozed puts in the second argument, as "%2$@" does, and "%1$@" would put in the count of breaks.
private func arguments(of format: String, from first: Int = 1) -> [Int: String]? {
    var next = first - 1
    var types: [Int: String] = [:]
    for match in format.matches(of: /%(?:(\d+)\$)?(@|lld|%)?/) {
        switch (match.1, match.2) {
        case (nil, "%"):
            continue
        case (let given, let type?) where type != "%":
            let position: Int
            if let given {
                position = Int(given) ?? 0
            } else {
                next += 1
                position = next
            }
            // An argument that two places take as different types.
            if types[position, default: String(type)] != type { return nil }
            types[position] = String(type)
        default:
            return nil
        }
    }
    return types
}

@Test func everyEnglishStringHasATranslationInEachLanguage() throws {
    // A string left out would show in English among the words of the language, and one that's no longer English is
    // unused.
    for language in try translations() {
        #expect(Set(try strings(in: language).keys) == Set(try strings(in: "en").keys), "\(language)")
        #expect(Set(try pluralStrings(in: language).keys) == Set(try pluralStrings(in: "en").keys), "\(language)")
    }
}

/// Whether `text` has no words: empty, or only spaces and line breaks.
private func isBlank(_ text: String) -> Bool {
    text.allSatisfy(\.isWhitespace)
}

@Test func noTranslationIsBlank() throws {
    // A blank string passes for the translation of English that takes no arguments, and would leave a menu item, a
    // button or a line of the menu without words.
    let english = try strings(in: "en")
    let englishCounts = try pluralStrings(in: "en")
    for language in try translations() {
        for (key, text) in try strings(in: language) where !isBlank(english[key] ?? "") {
            #expect(!isBlank(text), "\(language): \(key)")
        }
        for (key, entry) in try pluralStrings(in: language) {
            let englishEntry = englishCounts[key] ?? [:]
            for (name, value) in entry {
                if let format = value as? String, !isBlank(englishEntry[name] as? String ?? "") {
                    #expect(!isBlank(format), "\(language): \(key)")
                }
                // The forms of the count. One that English doesn't have, such as few, stands in for English's other.
                guard let forms = value as? [String: String] else { continue }
                let englishForms = englishEntry[name] as? [String: String] ?? [:]
                for (form, text) in forms where !form.hasPrefix("NSString")
                    && !isBlank(englishForms[form] ?? englishForms["other"] ?? "") {
                    #expect(!isBlank(text), "\(language): \(key): \(form)")
                }
            }
        }
    }
}

@Test func eachTranslationTakesTheArgumentsOfItsEnglish() throws {
    // The code passes the arguments in the order of the English. A translation can put them elsewhere, by their
    // positions, but one that it left out, took as another type, or looked for at a position past the last, would
    // show the wrong thing or crash.
    let english = try strings(in: "en")
    for language in try translations() {
        for (key, text) in try strings(in: language) {
            if let englishArguments = arguments(of: english[key] ?? ""), !englishArguments.isEmpty {
                #expect(arguments(of: text) == englishArguments, "\(language): \(key)")
            } else {
                // Text that takes no arguments is shown as it is, so its "%" is a percent sign, as in "At 0% the
                // border disappears.", and an argument or "%%" would show as typed.
                #expect(text.firstMatch(of: /%(?:\d+\$)?(?:@|lld|%)/) == nil, "\(language): \(key)")
            }
        }
    }
}

/// The variables that put the counts in a format, by the position of the count that each takes, such as
/// [1: "breaks", 2: "snoozed"] for "Today: %#@breaks@ · %#@snoozed@". A position such as "%2$#@snoozed@" puts a count
/// elsewhere in a sentence.
private func variables(of format: String) -> [Int: String] {
    var next = 0
    var variables: [Int: String] = [:]
    for match in format.matches(of: /%(?:(\d+)\$)?#@(\w+)@/) {
        if let given = match.1 {
            variables[Int(given) ?? 0] = String(match.2)
        } else {
            next += 1
            variables[next] = String(match.2)
        }
    }
    return variables
}

@Test func eachTranslatedCountTakesTheArgumentsOfItsEnglish() throws {
    let english = try pluralStrings(in: "en")
    for language in try translations() {
        for (key, entry) in try pluralStrings(in: language) {
            let format = try #require(entry["NSStringLocalizedFormatKey"] as? String)
            let englishEntry = try #require(english[key])
            // The counts are the only arguments, and each is put in by the variable that puts it in in English, as the
            // code passes them in the order of the English. A translation can still put them in another order, by
            // their positions.
            let counts = variables(of: format)
            #expect(counts == variables(of: englishEntry["NSStringLocalizedFormatKey"] as? String ?? ""),
                    "\(language): \(key)")
            #expect(arguments(of: format.replacing(/%(?:\d+\$)?#@\w+@/, with: "")) == [:], "\(language): \(key)")
            for (position, name) in counts {
                let forms = try #require(entry[name] as? [String: String], "\(language): \(key): \(name)")
                let englishForms = try #require(englishEntry[name] as? [String: String])
                // The rule, and the type that the code passes the count as.
                #expect(forms["NSStringFormatSpecTypeKey"] == englishForms["NSStringFormatSpecTypeKey"],
                        "\(language): \(key): \(name)")
                #expect(forms["NSStringFormatValueTypeKey"] == englishForms["NSStringFormatValueTypeKey"],
                        "\(language): \(key): \(name)")
                // A language has the forms of a count that it needs, which can be others than English's one and
                // other, such as few and many, but always has other.
                #expect(forms["other"] != nil, "\(language): \(key): \(name)")
                for (form, text) in forms where !form.hasPrefix("NSString") {
                    #expect(["zero", "one", "two", "few", "many", "other"].contains(form),
                            "\(language): \(key): \(name): \(form)")
                    // Both languages spell out one and two here. Arabic also spells out zero.
                    let spelledOut = (["ar", "he"].contains(language) && ["one", "two"].contains(form))
                        || (language == "ar" && form == "zero")
                    if spelledOut && arguments(of: text) == [:] { continue }
                    // A position in a form is one among the arguments of the whole format, so it has to be the
                    // count's own, or the form would show another count.
                    #expect(arguments(of: text, from: position)
                        == arguments(of: englishForms[form] ?? englishForms["other"] ?? "", from: position),
                            "\(language): \(key): \(name): \(form)")
                }
            }
        }
    }
}

@Test func eachLanguageHasTheSameFormsForEachOfItsCounts() throws {
    // The forms that a count needs follow the language's rules for numbers, whatever it counts. A count that lacks a
    // form that the language's other counts have would take the one for other instead, such as for 2 in Slovenian
    // without two.
    for language in try languages() {
        // Each set of forms, with the counts that have it.
        var countsByForms: [Set<String>: [String]] = [:]
        for (key, entry) in try pluralStrings(in: language) {
            for (name, value) in entry {
                guard let forms = value as? [String: String] else { continue }
                countsByForms[Set(forms.keys.filter { !$0.hasPrefix("NSString") }), default: []]
                    .append("\(key): \(name)")
            }
        }
        #expect(countsByForms.count == 1, "\(language): \(countsByForms)")
    }
}

@Test func theCountsOfShortBreaksTakeTheirFormInItalian() {
    // Italian has a form for one, and for any other count, as English does.
    let italian = Locale(identifier: "it_IT")
    #expect(String(bradipo: "\(number: 1) short breaks until the long break", locale: italian)
        == "1 pausa breve prima della pausa lunga")
    #expect(String(bradipo: "\(number: 3) short breaks until the long break", locale: italian)
        == "3 pause brevi prima della pausa lunga")
    #expect(String(bradipo: "Next cycle · \(number: 1) short breaks", locale: italian)
        == "Prossimo ciclo · 1 pausa breve")
}

@Test func anItalianReaderElsewhereGetsItalianText() {
    // Italian in the US, as when bradipo is chosen to be Italian on a Mac set to English in the US. The table goes by
    // the language alone, whatever the region and the clock.
    let locale = Locale.interface(current: Locale(identifier: "it_US"), own: "en_US", localization: "it")
    #expect(String(bradipo: "Restart Timer", locale: locale) == "Riavvia timer")
    #expect(String(bradipo: "\(number: 3) short breaks until the long break", locale: locale)
        == "3 pause brevi prima della pausa lunga")
    #expect(DurationDraft.title(450, in: locale) == "7 min 30 s")
}

@Test func russianBreakCountsFollowTheLastDigits() {
    let russian = Locale(identifier: "ru")
    func nextCycle(_ count: Int) -> String {
        String(bradipo: "Next cycle · \(number: count) short breaks", locale: russian)
    }
    #expect(nextCycle(1) == "Следующий цикл · 1 короткий перерыв")
    #expect(nextCycle(2) == "Следующий цикл · 2 коротких перерыва")
    #expect(nextCycle(5) == "Следующий цикл · 5 коротких перерывов")
    #expect(nextCycle(11) == "Следующий цикл · 11 коротких перерывов")
    #expect(nextCycle(21) == "Следующий цикл · 21 короткий перерыв")
}

@Test func arabicBreakCountsUseTheDualAndDistinguishThreeFromEleven() {
    let arabic = Locale(identifier: "ar_SA")
    func nextCycle(_ count: Int) -> String {
        // Foundation can surround a Western number in Arabic text with invisible directionality isolates.
        String(bradipo: "Next cycle · \(number: count) short breaks", locale: arabic)
            .replacingOccurrences(of: "\u{2068}", with: "").replacingOccurrences(of: "\u{2069}", with: "")
    }
    #expect(nextCycle(0) == "الدورة التالية · لا استراحات قصيرة")
    #expect(nextCycle(1) == "الدورة التالية · استراحة قصيرة واحدة")
    #expect(nextCycle(2) == "الدورة التالية · استراحتان قصيرتان")
    #expect(nextCycle(3) == "الدورة التالية · 3 استراحات قصيرة")
    #expect(nextCycle(11) == "الدورة التالية · 11 استراحة قصيرة")
    #expect(nextCycle(100) == "الدورة التالية · 100 استراحة قصيرة")
}

@Test func slovenianBreakCountsUseTheDualEvenAfterAHundred() {
    let locale = Locale(identifier: "sl_SI")
    func nextCycle(_ count: Int) -> String {
        String(bradipo: "Next cycle · \(number: count) short breaks", locale: locale)
    }
    #expect(nextCycle(1) == "Naslednji cikel · 1 kratek odmor")
    #expect(nextCycle(2) == "Naslednji cikel · 2 kratka odmora")
    #expect(nextCycle(3) == "Naslednji cikel · 3 kratki odmori")
    #expect(nextCycle(5) == "Naslednji cikel · 5 kratkih odmorov")
    #expect(nextCycle(102) == "Naslednji cikel · 102 kratka odmora")
}

@Test func lithuanianBreakCountsDistinguishTeensFromOtherNumbersEndingInOneOrTwo() {
    let locale = Locale(identifier: "lt_LT")
    func nextCycle(_ count: Int) -> String {
        String(bradipo: "Next cycle · \(number: count) short breaks", locale: locale)
    }
    #expect(nextCycle(11) == "Kitas ciklas · 11 trumpų pertraukų")
    #expect(nextCycle(12) == "Kitas ciklas · 12 trumpų pertraukų")
    #expect(nextCycle(21) == "Kitas ciklas · 21 trumpa pertrauka")
    #expect(nextCycle(22) == "Kitas ciklas · 22 trumpos pertraukos")
}

@Test func everySettingHasItsWordsInEachLanguage() throws {
    // The lookup stops a debug build at text whose key the English table lacks, but only at text that a test looks
    // up. Settings shows the title of each section and setting, a detail under some, and more about a few behind a
    // button, and finds them by their keywords too.
    let english = Locale(identifier: "en")
    for language in try languages() {
        let locale = Locale(identifier: language)
        let table = try strings(in: language)
        // Each reads as the language's table has its English. One that missed the table would read in English.
        for section in SettingsSection.allCases {
            #expect(section.title(in: locale) == table[section.title(in: english)], "\(language): \(section)")
        }
        for setting in Setting.allCases {
            #expect(setting.title(in: locale) == table[setting.title(in: english)], "\(language): \(setting)")
            #expect(setting.detail(in: locale) == setting.detail(in: english).flatMap { table[$0] },
                    "\(language): \(setting)")
            #expect(setting.info(in: locale) == setting.info(in: english).flatMap { table[$0] },
                    "\(language): \(setting)")
            _ = setting.keywords(in: locale)
        }
    }
}

@Test func theAppOffersTheLanguagesOfTheStringsTables() throws {
    // macOS picks the app's language from those its Info.plist lists, and the text comes from the table for that
    // language. A language listed without a table would leave its readers with English text and dates in their
    // language, and a table without its language listed would never be read.
    let data = try Data(contentsOf: package.appending(path: "Resources/Info.plist"))
    let info = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    #expect(Set(try #require(info["CFBundleLocalizations"] as? [String])) == Set(try languages()))
    // The language of someone who reads none of them.
    #expect(info["CFBundleDevelopmentRegion"] as? String == "en")
}

@Test func theReadmeCountsTheLanguagesOfTheStringsTables() throws {
    // The README says how many languages bradipo comes in, which a new table would leave one short.
    let readme = try String(contentsOf: package.appending(path: "README.md"), encoding: .utf8)
    #expect(readme.contains("\(try languages().count) languages"))
}
