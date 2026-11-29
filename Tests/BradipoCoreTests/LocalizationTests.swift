import BradipoCore
import Foundation
import Testing

/// The folder of the strings tables in the sources, which the tests read as they're written.
private let resources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appending(path: "Sources/BradipoCore/Resources")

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
    // The key is the English for any count other than one, with the count put in.
    for (key, entry) in try pluralStrings(in: "en") {
        let format = try #require(entry["NSStringLocalizedFormatKey"] as? String)
        let variable = try #require(format.firstMatch(of: /%#@(\w+)@/))
        let forms = try #require(entry[String(variable.1)] as? [String: String])
        #expect(format.replacingOccurrences(of: String(variable.0), with: forms["other"] ?? "") == key)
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
    // German has no strings table, so its reader gets English words, around German units of time.
    #expect(String(bradipo: "Restart Timer", locale: Locale(identifier: "de_DE")) == "Restart Timer")
    #expect(BreakTimer.spoken(seconds: 120, locale: Locale(identifier: "de_DE")) == "2 Minuten")
    #expect(DurationDraft.title(450, in: Locale(identifier: "ja_JP")) == "7 min 30 sec")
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
