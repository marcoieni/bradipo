import BradipoCore
import Foundation
import Testing
@testable import bradipo

@MainActor @Test func restoringSettingsKeepsThePauseAndFallsBackToTheLaunchDefaults() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults)
    defaults.set(123, forKey: DefaultsKey.workSeconds)
    defaults.set("", forKey: DefaultsKey.shortBreakPhrases)
    defaults.set("custom", forKey: DefaultsKey.breakStartShortcut)
    defaults.set("Custom shortcut", forKey: DefaultsKey.breakStartShortcutName)
    defaults.set(["com.example.app": "Example"], forKey: DefaultsKey.appsHoldingBreaks)
    #expect(DefaultsKey.hasCustomSettings(in: defaults, domain: suite))

    // A timed pause and system preferences share the domain with the settings.
    let deadline = Date(timeIntervalSince1970: 2_000_000_000)
    defaults.set(deadline, forKey: DefaultsKey.pauseEnd)
    defaults.set(["it"], forKey: "AppleLanguages")
    DefaultsKey.restoreSettings(in: defaults)

    let saved = try #require(defaults.persistentDomain(forName: suite))
    #expect(Set(saved.keys) == [DefaultsKey.pauseEnd, "AppleLanguages"])
    #expect(saved[DefaultsKey.pauseEnd] as? Date == deadline)
    #expect(saved["AppleLanguages"] as? [String] == ["it"])
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == Int(BreakTimer.defaultWorkDuration))
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == BreakPhrases.initialText(for: .short))
    #expect(!DefaultsKey.hasCustomSettings(in: defaults, domain: suite))
}

@MainActor @Test func choosingTheOriginalValuesAgainLeavesNothingToRestore() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults)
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
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults)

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

@MainActor @Test func onlySettingsAndBannerPlacementsSavedByThisAppCanBeRestored() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let inheritedSuite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    let inherited = try #require(UserDefaults(suiteName: inheritedSuite))
    defer {
        defaults.removePersistentDomain(forName: suite)
        inherited.removePersistentDomain(forName: inheritedSuite)
    }
    DefaultsKey.registerSettings(in: defaults)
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
