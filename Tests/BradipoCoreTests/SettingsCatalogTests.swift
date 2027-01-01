import BradipoCore
import Foundation
import Testing

@Test func everySettingHasOnePlaceInTheWindow() {
    // A setting left out of every section would show nowhere, and one listed twice would show twice.
    let placed = SettingsSection.allCases.flatMap { $0.groups.joined() }
    #expect(placed.count == Setting.allCases.count)
    #expect(Set(placed) == Set(Setting.allCases))
}

/// The code in an info or a row's problem, in the order it comes, read the way the row reads it: the text that
/// Foundation's Markdown parser marks as code. Splitting at the backticks instead would still count the code after a
/// backtick that a translation lost, which shows as words.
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

@Test func theCommandThatAScriptRowAsksForIsCodeInEveryLanguage() throws {
    // The row reads its problem as inline Markdown, as the info button reads an info, so the command shows in a
    // monospaced font. A translation that changed it or lost a backtick would show it as words, or with a stray
    // backtick. The words are the ones the row shows, taken from the problem rather than copied here, so the test
    // follows them if they're reworded.
    for language in try languages() {
        let words = BreakScript.Problem.notExecutable.words(in: Locale(identifier: language))
        #expect(try code(in: words) == ["chmod +x"], "\(language)")
    }
}

@Test func theSnoozeRowSaysTheLongestASnoozeLastsWhileTheWorkIntervalIsShorter() {
    // The pop-up shows the 10 minutes set, but no snooze lasts longer than the 5 of the work interval: the banner's
    // button and the tooltip of the menu's say so during a break. The shorter lengths they offer last as they say.
    #expect(Setting.snoozeLength.delayNote(for: 600, workDuration: 300, in: english)
        == "The work interval is shorter, so a snooze lasts at most 5 min.")
}

@Test func theSnoozeRowAddsNothingWhileASnoozeLastsAsLongAsTheLengthSet() {
    // The default 2-minute snooze length within the default 20-minute work interval.
    #expect(Setting.snoozeLength.delayNote(for: 120, workDuration: 1200, in: english) == nil)
}

@Test func aSnoozeLengthAsLongAsTheWorkIntervalLastsInFull() {
    // Nothing is cut short, so the row has nothing to add.
    #expect(Setting.snoozeLength.delayNote(for: 300, workDuration: 300, in: english) == nil)
}

@Test func theSnoozeRowWritesTheLongestSnoozeAsThePopUpWritesLengths() {
    // A custom work interval of 1:30 holds a 2-minute snooze to 1:30, written in the units of the pop-up's lengths.
    #expect(Setting.snoozeLength.delayNote(for: 120, workDuration: 90, in: english)
        == "The work interval is shorter, so a snooze lasts at most 1 min 30 sec.")
}

@Test func theSnoozeRowSaysTheLongestSnoozeInTheLanguageOfTheWindow() {
    // The line and the length in it are both in Italian, as the rest of the row is.
    #expect(Setting.snoozeLength.delayNote(for: 600, workDuration: 300, in: Locale(identifier: "it"))
        == "L’intervallo di lavoro è più breve, quindi un posticipo dura al massimo 5 min.")
}

private let gracePeriods: [Setting] = [.meetingGracePeriod, .appGracePeriod]

@Test(arguments: gracePeriods)
func theGracePeriodRowSaysTheLongestItLastsWhileTheWorkIntervalIsShorter(setting: Setting) {
    // The pop-up shows the minute set, but a grace period lasts no longer than the 30 seconds of the work interval.
    #expect(setting.delayNote(for: 60, workDuration: 30, in: english)
        == "The work interval is shorter, so the grace period lasts at most 30 sec.")
}

@Test(arguments: gracePeriods)
func theGracePeriodRowAddsNothingWhileItLastsAsLongAsItsSet(setting: Setting) {
    // A 20-second grace period within the default 20-minute work interval.
    #expect(setting.delayNote(for: 20, workDuration: 1200, in: english) == nil)
}

@Test(arguments: gracePeriods)
func aGracePeriodAsLongAsTheWorkIntervalLastsInFull(setting: Setting) {
    #expect(setting.delayNote(for: 30, workDuration: 30, in: english) == nil)
}

@Test(arguments: gracePeriods)
func aGracePeriodThatsOffHasNothingToCutShort(setting: Setting) {
    // Off, as until Settings turns it on, even within the shortest work interval.
    #expect(setting.delayNote(for: 0, workDuration: 1, in: english) == nil)
}

@Test(arguments: gracePeriods)
func theGracePeriodRowWritesTheLongestAsThePopUpWritesLengths(setting: Setting) {
    // A custom work interval of 1:30 holds a custom 5-minute grace period to 1:30.
    #expect(setting.delayNote(for: 300, workDuration: 90, in: english)
        == "The work interval is shorter, so the grace period lasts at most 1 min 30 sec.")
}

@Test(arguments: gracePeriods)
func theGracePeriodRowSaysTheLongestInTheLanguageOfTheWindow(setting: Setting) {
    #expect(setting.delayNote(for: 60, workDuration: 30, in: Locale(identifier: "it"))
        == "L’intervallo di lavoro è più breve, quindi il periodo di tolleranza dura al massimo 30 s.")
}

@Test func theBannerRowSaysABreakShowsNothingWithoutTheBannerWhileTheGlowIsAtZero() {
    // In place of its detail, which says that without the banner a break shows only the glow. It says so whether the
    // banner is on or off: with it on, it's what turning it off would leave.
    #expect(Setting.showBannerDetail(glowIntensity: 0, in: english)
        == "The border glow is at 0%, so without the banner a break shows nothing.")
}

@Test func theBannerRowKeepsItsDetailWhileTheOverlayDrawsAGlow() {
    // The slider shows 0.4% as 0%, but the overlay still draws it.
    #expect(Setting.showBannerDetail(glowIntensity: 0.004, in: english) == nil)
    #expect(Setting.showBannerDetail(glowIntensity: 0.26, in: english) == nil)
}

@Test func theRowOfTheAppsThatHoldBreaksSaysWhenTheyDo() {
    // The switch above the row decides it, so the detail follows the switch.
    #expect(Setting.appsHoldingBreaks.detail(in: english)
        == "A break that comes due waits while one of them is in front.")
    #expect(Setting.appsHoldingBreaksWhileOpenDetail(in: english)
        == "A break that comes due waits while one of them is open.")
    // The info of the row says where the switch is.
    #expect(SettingsSection.apps.groups.contains([.holdWhileAppsAreOpen, .appsHoldingBreaks]))
}

@Test func theLongBreaksSwitchIsInAnotherSectionThanTheirPhrases() {
    // Which is why the greyed-out phrases say where the switch is, while every other row that greys out sits under its
    // switch.
    #expect(Setting.longBreaks.section == .rhythm)
    #expect(Setting.longBreakPhrases.section == .breakScreen)
}

@Test func theLongBreakPhrasesNameTheirSwitchAndItsSectionAsTheWindowDoes() {
    #expect(Setting.longBreakPhrasesOffDetail(in: english) == "Turn on Long breaks in Rhythm to edit them.")
}

@Test func theLongBreakPhrasesNameTheSectionFirstWhereTheLanguageDoes() {
    // Japanese says where before what, so its table puts the section's name, the second argument, first.
    #expect(Setting.longBreakPhrasesOffDetail(in: Locale(identifier: "ja"))
        == "編集するには、「休憩の間隔」で「長い休憩」をオンにしてください。")
}

@Test func restoringDefaultsSaysItTurnsOffLaunchAtLoginWhenThatsAllItChanges() {
    // Launch at login alone enables the button, and there are no settings saved to clear.
    #expect(Setting.restoreDefaultsMessage(turnsOffLaunchAtLogin: true, in: english)
        == "Launch at login will be turned off.")
}

@Test func restoringDefaultsSaysItClearsTheSettingsSavedWhileTheMacDoesntLaunchItAtLogin() {
    #expect(Setting.restoreDefaultsMessage(clearsSettings: true, in: english)
        == "Your custom schedules, break phrases, and automation choices will be cleared.")
}

@Test func restoringDefaultsSaysOnlyThatItTurnsTheHistoryOnAgainWhenThatsAllItChanges() {
    // Turning the history off is the only change, so there are no schedules, phrases, or automation choices to clear.
    #expect(Setting.restoreDefaultsMessage(turnsOnHistory: true, in: english) == "The history will be turned on again.")
}

@Test func restoringDefaultsSaysItTurnsTheHistoryOnAgainInTheLanguageOfTheWindow() {
    #expect(Setting.restoreDefaultsMessage(turnsOnHistory: true, in: Locale(identifier: "it"))
        == "La conservazione della cronologia delle pause verrà riattivata.")
}

@Test func restoringDefaultsSaysAllItDoes() {
    #expect(Setting.restoreDefaultsMessage(clearsSettings: true, turnsOnHistory: true, turnsOffLaunchAtLogin: true,
                                           in: english)
        == "Your custom schedules, break phrases, and automation choices will be cleared.\nThe history will be turned on again.\nLaunch at login will be turned off.")
}
