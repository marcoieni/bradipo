import BradipoCore
import Foundation
import Testing

@Test func everySettingHasOnePlaceInTheWindow() {
    // A setting left out of every section would show nowhere, and one listed twice would show twice.
    let placed = SettingsSection.allCases.flatMap { $0.groups.joined() }
    #expect(placed.count == Setting.allCases.count)
    #expect(Set(placed) == Set(Setting.allCases))
}

/// The code in an info, in the order it comes, read the way the info button reads it: the text that Foundation's
/// Markdown parser marks as code. Splitting at the backticks instead would still count the code after a backtick that
/// a translation lost, which shows as words.
private func code(in info: String?) throws -> [String] {
    guard let info else { return [] }
    let inline = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
    let parsed = try AttributedString(markdown: info, options: inline)
    return parsed.runs.filter { $0.inlinePresentationIntent?.contains(.code) == true }
        .map { String(parsed[$0.range].characters) }
}

private let english = Locale(identifier: "en")

@Test func theScriptInfoNamesWhatAScriptIsTold() throws {
    // People type these names and values into their scripts, so they're spelled out here rather than taken from the
    // code, as where `BreakScript` is checked to pass them.
    let named = Set(try code(in: Setting.startScript.info(in: english)))
    #expect(named.isSuperset(of: ["BRADIPO_EVENT", "break-start", "break-end", "BRADIPO_BREAK", "short", "long"]))
    // One script can serve both rows, which is why it's told the event.
    #expect(Setting.endScript.info(in: english) == Setting.startScript.info(in: english))
}

@Test func theShortcutInfoNamesWhatAShortcutIsGiven() throws {
    // The keys and the values of the input that a shortcut gets, for each event and each kind of break.
    var given: Set<String> = []
    for event in [BreakEvent.started(.short), .started(.long), .ended(.short), .ended(.long)] {
        let input = try JSONSerialization.jsonObject(with: Data(BreakShortcut.input(for: event).utf8))
        for (key, value) in try #require(input as? [String: String]) {
            given.insert(key)
            given.insert(value)
        }
    }
    #expect(given == ["event", "break", "break-start", "break-end", "short", "long"])
    #expect(Set(try code(in: Setting.startShortcut.info(in: english))) == given)
    #expect(Setting.endShortcut.info(in: english) == Setting.startShortcut.info(in: english))
}

@Test func theCodeOfAnInfoIsTheSameInEveryLanguage() throws {
    // Someone types the code as it is, so a translation that changed it, left it out, or lost a backtick, which
    // would show words as code, would mislead. Its order can differ, as the order of the words around it does.
    for language in try languages() {
        let locale = Locale(identifier: language)
        for setting in Setting.allCases {
            let translated = try code(in: setting.info(in: locale)).sorted()
            #expect(translated == (try code(in: setting.info(in: english)).sorted()), "\(language): \(setting)")
        }
    }
}

@Test func theSnoozeRowSaysHowLongASnoozeLastsWhileTheWorkIntervalIsShorter() {
    // The pop-up shows the 10 minutes set, but a snooze lasts the 5 of the work interval, as the banner's button and
    // the menu's "Back in 5 min" say during a break. The row says so between breaks too, under what a snooze does.
    #expect(Setting.snoozeLengthDetail(snoozeDuration: 600, workDuration: 300, in: english) == """
        A snoozed break doesn't count toward the long break. A break of the same kind comes back after this long.
        The work interval is shorter, so a snooze lasts 5 min.
        """)
}

@Test func theSnoozeRowSaysNoMoreWhileASnoozeLastsAsLongAsTheLengthSet() {
    // The default 2-minute snooze length within the default 20-minute work interval.
    #expect(Setting.snoozeLengthDetail(snoozeDuration: 120, workDuration: 1200, in: english)
        == Setting.snoozeLength.detail(in: english))
}

@Test func aSnoozeLengthAsLongAsTheWorkIntervalLastsInFull() {
    // Nothing is cut short, so the row has nothing to add.
    #expect(Setting.snoozeLengthDetail(snoozeDuration: 300, workDuration: 300, in: english)
        == Setting.snoozeLength.detail(in: english))
}

@Test func theSnoozeRowWritesTheLengthAsThePopUpDoes() {
    // A custom work interval of 1:30 holds a 2-minute snooze to 1:30, written in the units of the pop-up's lengths.
    let detail = Setting.snoozeLengthDetail(snoozeDuration: 120, workDuration: 90, in: english)
    #expect(detail?.hasSuffix("\nThe work interval is shorter, so a snooze lasts 1 min 30 sec.") == true)
}

@Test func theSnoozeRowSaysHowLongASnoozeLastsInTheLanguageOfTheWindow() {
    // The line and the length in it are both in Italian, as the rest of the row is.
    #expect(Setting.snoozeLengthDetail(snoozeDuration: 600, workDuration: 300, in: Locale(identifier: "it")) == """
        Una pausa posticipata non conta ai fini della pausa lunga. Dopo questo tempo ne torna una dello stesso tipo.
        L’intervallo di lavoro è più breve, quindi il posticipo dura 5 min.
        """)
}
