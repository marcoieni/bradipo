import BradipoCore
import Foundation
import Testing
@testable import bradipo

private extension DefaultsKey {
    /// Whether there are settings for Restore Defaults to restore.
    @MainActor static func hasCustomSettings(in defaults: UserDefaults, domain: String) -> Bool {
        !customSettings(in: defaults, domain: domain).isEmpty
    }
}

@MainActor @Test func restoringSettingsKeepsThePauseAndFallsBackToTheLaunchDefaults() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(123, forKey: DefaultsKey.workSeconds)
    defaults.set("", forKey: DefaultsKey.shortBreakPhrases)
    defaults.set("custom", forKey: DefaultsKey.breakStartShortcut)
    defaults.set("Custom shortcut", forKey: DefaultsKey.breakStartShortcutName)
    defaults.set(["com.example.app": "Example"], forKey: DefaultsKey.appsHoldingBreaks)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    // A timed pause, system preferences and the Settings window's frame, which AppKit saves under the window's
    // autosave name, share the domain with the settings.
    let deadline = Date(timeIntervalSince1970: 2_000_000_000)
    defaults.set(deadline, forKey: DefaultsKey.pauseEnd)
    defaults.set(["it"], forKey: "AppleLanguages")
    let windowFrame = "NSWindow Frame \(SettingsWindow.frameName)"
    let savedFrame = "100 200 900 600 0 0 1440 875 "
    defaults.set(savedFrame, forKey: windowFrame)
    DefaultsKey.restoreSettings(in: defaults)

    let saved = try #require(defaults.persistentDomain(forName: suite))
    // The window keeps its size and place, as it isn't a setting. It doesn't count as one left to restore either,
    // which the last expectation checks with the frame still saved.
    #expect(Set(saved.keys) == [DefaultsKey.pauseEnd, "AppleLanguages", windowFrame])
    #expect(saved[DefaultsKey.pauseEnd] as? Date == deadline)
    #expect(saved["AppleLanguages"] as? [String] == ["it"])
    #expect(saved[windowFrame] as? String == savedFrame)
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == Int(BreakTimer.defaultWorkDuration))
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == BreakPhrases.initialText(for: .short))
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func choosingTheOriginalValuesAgainLeavesNothingToRestore() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    // Choosing the original menu item, switching a toggle back off, and removing the last app all leave saved keys.
    defaults.set(MenuBarCountdown.always.rawValue, forKey: DefaultsKey.menuBarCountdown)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    defaults.set(MenuBarCountdown.default.rawValue, forKey: DefaultsKey.menuBarCountdown)
    defaults.set(false, forKey: DefaultsKey.workingHoursOnly)
    defaults.set([:], forKey: DefaultsKey.appsHoldingBreaks)
    defaults.set(AlertSound.breakStartDefault, forKey: DefaultsKey.breakStartSoundName)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    // An empty phrase list is a choice of its own, while an empty script path means the original "no script".
    defaults.set("", forKey: DefaultsKey.breakStartScript)
    defaults.set("", forKey: DefaultsKey.shortBreakPhrases)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    defaults.set(BreakPhrases.initialText(for: .short), forKey: DefaultsKey.shortBreakPhrases)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func settingsThatReadAsTheirDefaultsLeaveNothingToRestore() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }

    defaults.set(" " + WorkingHours.default.rawValue, forKey: DefaultsKey.workingHours)
    defaults.set("", forKey: DefaultsKey.breakStartSoundName)
    defaults.set("unknown sound", forKey: DefaultsKey.breakEndSoundName)
    defaults.set("unknown mode", forKey: DefaultsKey.menuBarCountdown)
    defaults.set(-1, forKey: DefaultsKey.accentColor)
    defaults.set(Double.nan, forKey: DefaultsKey.borderGlowIntensity)
    defaults.set("YES", forKey: DefaultsKey.showBreakBanner)
    defaults.set("Old shortcut name", forKey: DefaultsKey.breakStartShortcutName)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    // Choosing another real sound still counts even while the sound switch is off.
    defaults.set("Tink", forKey: DefaultsKey.breakEndSoundName)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func theGracePeriodAfterAMeetingIsOffUntilALengthIsChosen() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(defaults.integer(forKey: DefaultsKey.meetingGracePeriodSeconds) == 0)

    // Choosing a length is a change that restoring settings undoes.
    defaults.set(10, forKey: DefaultsKey.meetingGracePeriodSeconds)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    DefaultsKey.restoreSettings(in: defaults)
    #expect(defaults.integer(forKey: DefaultsKey.meetingGracePeriodSeconds) == 0)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    // Choosing Off again saves 0, which leaves nothing to restore.
    defaults.set(0, forKey: DefaultsKey.meetingGracePeriodSeconds)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    // A negative length, which only an edit by hand saves, shows as Off too. Held to 0:01, as the other lengths are,
    // it would count as a change that Settings doesn't show.
    defaults.set(-5, forKey: DefaultsKey.meetingGracePeriodSeconds)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func fullScreenOnlyHoldsBreaksWhenTurnedOn() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(!defaults.bool(forKey: DefaultsKey.deferBreaksInFullScreen))
    defaults.set(true, forKey: DefaultsKey.deferBreaksInFullScreen)
    DefaultsKey.restoreSettings(in: defaults)
    #expect(!defaults.bool(forKey: DefaultsKey.deferBreaksInFullScreen))
}

@MainActor @Test func appsOnlyHoldBreaksWhileOpenWhenTurnedOn() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(!defaults.bool(forKey: DefaultsKey.holdBreaksWhileAppsAreOpen))
    defaults.set(true, forKey: DefaultsKey.holdBreaksWhileAppsAreOpen)
    DefaultsKey.restoreSettings(in: defaults)
    #expect(!defaults.bool(forKey: DefaultsKey.holdBreaksWhileAppsAreOpen))
}

@MainActor @Test func theGracePeriodAfterAnAppIsOffUntilALengthIsChosen() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(defaults.integer(forKey: DefaultsKey.appGracePeriodSeconds) == 0)

    // Choosing a length is a change that restoring settings undoes.
    defaults.set(10, forKey: DefaultsKey.appGracePeriodSeconds)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    DefaultsKey.restoreSettings(in: defaults)
    #expect(defaults.integer(forKey: DefaultsKey.appGracePeriodSeconds) == 0)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    // A negative length, which only an edit by hand saves, shows as Off, which leaves nothing to restore. Held to 0:01,
    // as the other lengths are, it would count as a change that Settings doesn't show.
    defaults.set(-5, forKey: DefaultsKey.appGracePeriodSeconds)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func theWarningBeforeABreakIsOffUntilALengthIsChosen() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(defaults.integer(forKey: DefaultsKey.breakWarningSeconds) == 0)

    // Choosing a length is a change that restoring settings undoes.
    defaults.set(30, forKey: DefaultsKey.breakWarningSeconds)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    DefaultsKey.restoreSettings(in: defaults)
    #expect(defaults.integer(forKey: DefaultsKey.breakWarningSeconds) == 0)
    // A negative length, which only an edit by hand saves, shows as Off, as for the grace periods.
    defaults.set(-5, forKey: DefaultsKey.breakWarningSeconds)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func onlySettingsAndBannerPlacementsSavedByThisAppCanBeRestored() throws {
    let (defaults, suite) = try registeredDefaults()
    let (inherited, inheritedSuite) = try emptyDefaults()
    defer {
        defaults.removePersistentDomain(forName: suite)
        inherited.removePersistentDomain(forName: inheritedSuite)
    }
    // Like a launch override, another domain can supply a value when the app has never saved its own.
    inherited.set("always", forKey: DefaultsKey.menuBarCountdown)
    inherited.set([0.3, 0.3, 1, 1], forKey: "breakCardPlacement.inherited")
    defaults.addSuite(named: inheritedSuite)
    #expect(defaults.string(forKey: DefaultsKey.menuBarCountdown) == "always")
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    defaults.set([0.2, 0.2, 1, 1], forKey: "breakCardPlacement.external")
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    BreakCardPlacement.resetAll(in: defaults)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func typingBackTheOriginalPhrasesLeavesNothingSaved() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    // What the domain holds itself, without the registered defaults that reading through `defaults` falls back to.
    func saved(_ kind: BreakKind = .short) -> String? {
        defaults.persistentDomain(forName: suite)?[kind.phrasesKey] as? String
    }
    // As the editor in Settings does: it saves the text with each change, and then forgets the original phrases.
    func type(_ text: String, for kind: BreakKind = .short) {
        defaults.set(text, forKey: kind.phrasesKey)
        DefaultsKey.forgetDefaultPhrases(for: kind, in: defaults, domain: suite)
    }
    let original = BreakPhrases.initialText(for: .short)

    // A phrase is added to the list, and then deleted again, as an undo does.
    type(original + "\nStretch your arms")
    #expect(saved() == original + "\nStretch your arms")
    type(original)
    // Saved, the list would stay in this language after a launch in another. With nothing saved, the next launch
    // registers the phrases in its own language, as it does for a list that was never edited.
    #expect(saved() == nil)
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == original)

    // An empty list is a choice of its own, which leaves the banner saying which kind of break it is.
    type("")
    #expect(saved() == "")

    // The original phrases in a language other than the app's are a choice too, which stays whatever language the
    // app is in.
    let italian = BreakPhrases.initialText(for: .short, in: Locale(identifier: "it_IT"))
    type(italian)
    #expect(saved() == italian)

    // Each kind of break has a list of its own: the short break's phrases typed for long breaks are a choice.
    type(original, for: .long)
    #expect(saved(.long) == original)
}

@MainActor @Test func restoringAListOfPhrasesForgetsItUntilAnUndoPutsItBack() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    func saved(_ kind: BreakKind = .short) -> String? {
        defaults.persistentDomain(forName: suite)?[kind.phrasesKey] as? String
    }
    func hasCustomPhrases(_ kind: BreakKind = .short) -> Bool {
        DefaultsKey.hasCustomPhrases(for: kind, in: defaults, domain: suite)
    }
    // The window's undo manager groups what each click does. Here each restore is a group of its own.
    let undoManager = UndoManager()
    undoManager.groupsByEvent = false
    defaults.set("Stretch your arms", forKey: DefaultsKey.shortBreakPhrases)
    // An emptied list is a choice of its own, which there's also something to restore from.
    defaults.set("", forKey: DefaultsKey.longBreakPhrases)
    #expect(hasCustomPhrases())
    #expect(hasCustomPhrases(.long))

    undoManager.beginUndoGrouping()
    DefaultsKey.restorePhrases(for: .short, in: defaults, domain: suite, undoManager: undoManager)
    undoManager.endUndoGrouping()
    // Nothing is saved, as for a list that was never edited, so the next launch registers the phrases in its own
    // language. Saving this language's phrases instead would keep them in it.
    #expect(saved() == nil)
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == BreakPhrases.initialText(for: .short))
    #expect(!hasCustomPhrases())
    // The other list keeps its own choice.
    #expect(saved(.long) == "")
    #expect(hasCustomPhrases(.long))

    // Undo puts back the list as it was typed, and redo restores the original phrases again.
    undoManager.undo()
    #expect(saved() == "Stretch your arms")
    #expect(hasCustomPhrases())
    undoManager.redo()
    #expect(saved() == nil)
    #expect(!hasCustomPhrases())
}

@MainActor @Test func restoringDefaultsLeavesNothingToUndo() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    // The Settings window's undo manager, which lasts as long as the app. Here each step is a group of its own.
    let undoManager = UndoManager()
    undoManager.groupsByEvent = false
    defaults.set("Stretch your arms", forKey: DefaultsKey.shortBreakPhrases)
    undoManager.beginUndoGrouping()
    DefaultsKey.restorePhrases(for: .short, in: defaults, domain: suite, undoManager: undoManager)
    undoManager.endUndoGrouping()
    // The editor's typing, whose steps aim at the text it showed rather than at the defaults.
    let typed = NSMutableString(string: "Stretch your arms")
    undoManager.beginUndoGrouping()
    undoManager.registerUndo(withTarget: typed) { $0.setString("Stretch") }
    undoManager.endUndoGrouping()
    #expect(undoManager.canUndo)

    DefaultsKey.restoreSettings(in: defaults, undoManager: undoManager)
    // Restore Defaults can't be undone, and ⌘Z after it would otherwise save the list it removed again, after a reset
    // the person confirmed, or apply the typing to the phrases that replaced what was typed.
    #expect(!undoManager.canUndo)
}

@MainActor @Test func launchingForgetsTheOriginalPhrasesThatEarlierVersionsSaved() throws {
    let (defaults, suite) = try emptyDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    func saved(_ kind: BreakKind) -> String? {
        defaults.persistentDomain(forName: suite)?[kind.phrasesKey] as? String
    }
    // Earlier versions saved the original phrases when an edit of them was undone, which kept them in the app's
    // language of the time. A launch registers the settings before anything reads them.
    defaults.set(BreakPhrases.initialText(for: .short), forKey: DefaultsKey.shortBreakPhrases)
    defaults.set(BreakPhrases.initialText(for: .long), forKey: DefaultsKey.longBreakPhrases)
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    #expect(saved(.short) == nil)
    #expect(saved(.long) == nil)

    // An emptied list, and the original phrases in another language, are choices that the next launch keeps.
    let italian = BreakPhrases.initialText(for: .long, in: Locale(identifier: "it_IT"))
    defaults.set("", forKey: DefaultsKey.shortBreakPhrases)
    defaults.set(italian, forKey: DefaultsKey.longBreakPhrases)
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    #expect(saved(.short) == "")
    #expect(saved(.long) == italian)
}

@MainActor @Test func phrasesReadInsteadOfTheSavedListLeaveItAlone() throws {
    let (defaults, suite) = try emptyDefaults()
    let key = DefaultsKey.shortBreakPhrases
    // Like `defaults -currentHost write`, which saves a value for this Mac alone. It's read before the value saved for
    // any Mac, which is the one the app saves and removes. Unlike a launch argument, which every set of defaults in
    // the process reads, it belongs to this test's suite alone. As that's named by a path, macOS keeps the value in
    // memory rather than in a file, and reads it the same.
    func setForThisMac(_ text: String?) {
        CFPreferencesSetValue(key as CFString, text.map { $0 as CFString }, suite as CFString,
                              kCFPreferencesCurrentUser, kCFPreferencesCurrentHost)
    }
    defer {
        setForThisMac(nil)
        defaults.removePersistentDomain(forName: suite)
    }
    func saved() -> String? { defaults.persistentDomain(forName: suite)?[key] as? String }
    let original = BreakPhrases.initialText(for: .short)

    // Someone saved a list of their own, and the original phrases saved for this Mac are read instead of it.
    defaults.set("Stretch your arms", forKey: key)
    setForThisMac(original)
    #expect(defaults.string(forKey: key) == original)
    // Neither a launch nor a change in the editor takes their list for the original phrases, which would delete it.
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    DefaultsKey.forgetDefaultPhrases(for: .short, in: defaults, domain: suite)
    #expect(saved() == "Stretch your arms")

    // A saved copy of the original phrases is still forgotten.
    defaults.set(original, forKey: key)
    DefaultsKey.forgetDefaultPhrases(for: .short, in: defaults, domain: suite)
    #expect(saved() == nil)
}

@MainActor @Test func theBreakHistoryIsntASettingButKeepingItIs() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(defaults.bool(forKey: DefaultsKey.keepBreakHistory))
    // The stores' wall clock says the moment of the break, so that the next launch doesn't leave it out as old,
    // whatever the date the tests run on.
    let date = Date(timeIntervalSince1970: 2_000_000_000)
    let store = BreakHistoryStore(defaults: defaults, notifications: NotificationCenter(), now: { date })
    store.recordBreak(at: date)
    // A history leaves nothing to restore, so it doesn't turn on Restore Defaults.
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) != nil)
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    // Turning the history off is a change like any other in Settings, and restoring settings turns it back on.
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    DefaultsKey.restoreSettings(in: defaults)
    #expect(defaults.bool(forKey: DefaultsKey.keepBreakHistory))
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
    // The history is still there for the next launch.
    #expect(BreakHistoryStore(defaults: defaults, notifications: NotificationCenter(), now: { date })
        .history.entries.count == 1)
}

@MainActor @Test func restoringDefaultsDoesntSayItClearsSettingsWhileTheHistoryIsTheOnlySettingChanged() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)

    // With every other setting at its default, there are no schedules, phrases, or automation choices to clear.
    // Launch at login, which macOS keeps rather than the settings, has a line of its own.
    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    let message = DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: true,
                                                     in: Locale(identifier: "en"))
    #expect(message == "The history will be turned on again.\nLaunch at login will be turned off.")
}

@MainActor @Test func restoringDefaultsSaysItClearsTheOtherSettingsAsWellAsTurningTheHistoryOnAgain() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    defaults.set(25 * 60, forKey: DefaultsKey.workSeconds)

    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    let message = DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: false,
                                                     in: Locale(identifier: "en"))
    #expect(message == "Your custom schedules, break phrases, and automation choices will be cleared.\nThe history will be turned on again.")
}

@MainActor @Test func restoringDefaultsAfterOnlyANewAccentColorWarnsAboutNothingElse() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(0xE0A050, forKey: DefaultsKey.accentColor)

    // The color enables the button, but it's no schedule, phrase, or automation choice, so the title stands alone.
    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    #expect(changed == [DefaultsKey.accentColor])
    #expect(DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: false,
                                               in: Locale(identifier: "en")) == "")
}

@MainActor @Test func restoringDefaultsAfterOnlyMovingTheBannerSaysOnlyThatLaunchAtLoginTurnsOff() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    // What dragging the banner on a display saves.
    defaults.set([0.2, 0.2, 1, 1], forKey: BreakCardPlacement.keyPrefix + "built-in")

    // The placement enables the button and restoring resets it, but the alert doesn't call it a schedule, a phrase,
    // or an automation choice. Launch at login keeps its own line.
    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    #expect(changed == [BreakCardPlacement.keyPrefix + "built-in"])
    #expect(DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: true,
                                               in: Locale(identifier: "en")) == "Launch at login will be turned off.")
}

@MainActor @Test func restoringDefaultsSaysItClearsBreakPhrasesTyped() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("Look out of the window", forKey: DefaultsKey.shortBreakPhrases)

    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    #expect(DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: false,
                                               in: Locale(identifier: "en"))
        == "Your custom schedules, break phrases, and automation choices will be cleared.")
}

@MainActor @Test func restoringDefaultsStillSaysItClearsAScriptChosenAlongsideOtherChanges() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(0xE0A050, forKey: DefaultsKey.accentColor)
    defaults.set([0.2, 0.2, 1, 1], forKey: BreakCardPlacement.keyPrefix + "built-in")
    defaults.set("/usr/local/bin/break-started", forKey: DefaultsKey.breakStartScript)

    // Changes the sentence doesn't name don't hide it while one it does name is there too.
    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    #expect(DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: false,
                                               in: Locale(identifier: "en"))
        == "Your custom schedules, break phrases, and automation choices will be cleared.")
}

// The calls on the edge of the alert's first sentence, each saved alone as Settings saves it. The sentence names every
// length or time, so the grace periods count although they're in Meetings and Apps. What holds breaks, or doesn't, is
// a condition rather than a time, so the switches and the lists of apps don't.
@MainActor @Test(arguments: [
    (DefaultsKey.longBreaksEnabled, false, true),
    (DefaultsKey.snoozeSeconds, 5 * 60, true),
    (DefaultsKey.breakWarningSeconds, 30, true),
    (DefaultsKey.workingHoursOnly, true, true),
    (DefaultsKey.workingHours, WorkingHours(start: 8 * 60, end: 16 * 60, days: .mondayToFriday).rawValue, true),
    (DefaultsKey.meetingGracePeriodSeconds, 2 * 60, true),
    (DefaultsKey.appGracePeriodSeconds, 2 * 60, true),
    (DefaultsKey.longBreakPhrases, "Walk to the window", true),
    (DefaultsKey.breakStartShortcut, "3D7B2E91-0C4F-4A6E-8B15-9F2A6C4E1D73", true),
    (DefaultsKey.breakEndShortcut, "8A1F3C52-6D0E-4B7A-9C21-5E4D3B2A1F06", true),
    (DefaultsKey.deferBreaksDuringMeetings, false, false),
    (DefaultsKey.cameraHoldsBreaks, false, false),
    (DefaultsKey.deferBreaksInFullScreen, true, false),
    (DefaultsKey.appsHoldingBreaks, ["com.example.game": "Example Game"], false),
    (DefaultsKey.holdBreaksWhileAppsAreOpen, true, false),
    (DefaultsKey.ignoredMeetingApps, ["com.example.call": "Example Call"], false),
    (DefaultsKey.strictBreaks, true, false),
    (DefaultsKey.breakStartSound, true, false),
    (DefaultsKey.showBreakBanner, false, false),
    (DefaultsKey.menuBarCountdown, MenuBarCountdown.always.rawValue, false),
    // A stale cached shortcut name with no identifier beside it. Choosing None in Settings clears both.
    (DefaultsKey.breakStartShortcutName, "Dim the Lights", false),
] as [(String, any Sendable, Bool)])
func restoringDefaultsWarnsAboutLengthsAndAutomationButNotWhatHoldsBreaks(key: String, value: any Sendable,
                                                                           warns: Bool) throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(value, forKey: key)

    // Every value differs from the default, so that a case without the sentence can't pass by changing nothing. A
    // cached name only labels a chosen shortcut, so on its own it's no change at all.
    let changed = DefaultsKey.customSettings(in: defaults, domain: suite)
    #expect(changed == (key == DefaultsKey.breakStartShortcutName ? [] : [key]))
    let message = DefaultsKey.restoreDefaultsMessage(changedKeys: changed, launchesAtLogin: false,
                                                     in: Locale(identifier: "en"))
    #expect(message == (warns ? "Your custom schedules, break phrases, and automation choices will be cleared." : ""))
}
