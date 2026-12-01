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
}
