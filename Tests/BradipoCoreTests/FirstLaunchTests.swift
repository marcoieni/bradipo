import BradipoCore
import Foundation
import Testing
@testable import bradipo

@Test func aFreshInstallAsksToLaunchAtLogin() {
    #expect(FirstLaunch.asksToLaunchAtLogin(savedKeys: [], launchedByLink: false, launchesAtLogin: false))
}

@Test func aLanguageChosenForBradipoBeforeItFirstRunsStillMakesAFreshInstall() {
    // System Settings saves a language chosen for an app in the app's preferences, and can list an app that hasn't run.
    #expect(FirstLaunch.asksToLaunchAtLogin(savedKeys: ["AppleLanguages"], launchedByLink: false,
                                            launchesAtLogin: false))
}

@Test func anUpgradeDoesNotAskToLaunchAtLogin() {
    // An earlier version that saved anything at all, even only the break history, ran on this Mac before.
    #expect(!FirstLaunch.asksToLaunchAtLogin(savedKeys: [DefaultsKey.breakHistory], launchedByLink: false,
                                             launchesAtLogin: false))
    #expect(!FirstLaunch.asksToLaunchAtLogin(savedKeys: ["AppleLanguages", DefaultsKey.workSeconds],
                                             launchedByLink: false, launchesAtLogin: false))
}

@Test func aLinkThatLaunchesBradipoIsNotHeldUpByTheQuestion() {
    #expect(!FirstLaunch.asksToLaunchAtLogin(savedKeys: [], launchedByLink: true, launchesAtLogin: false))
}

@Test func aLoginItemThatIsOnAlreadyIsNotAskedAbout() {
    // As after deleting bradipo's preferences while Launch at login was on.
    #expect(!FirstLaunch.asksToLaunchAtLogin(savedKeys: [], launchedByLink: false, launchesAtLogin: true))
}

@MainActor @Test func askingOnceKeepsBradipoFromAskingAgainEvenAfterRestoreDefaults() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // The first launch of a fresh install saves the note as it asks, and nothing else yet.
    defaults.set(true, forKey: DefaultsKey.askedToLaunchAtLogin)
    let afterAsking = try #require(defaults.persistentDomain(forName: suite))
    #expect(!FirstLaunch.asksToLaunchAtLogin(savedKeys: afterAsking.keys, launchedByLink: false,
                                             launchesAtLogin: false))

    // Restore Defaults turns Launch at login off, and someone who chose it did so in Settings, by the switch.
    defaults.set(123, forKey: DefaultsKey.workSeconds)
    DefaultsKey.restoreSettings(in: defaults)
    let afterRestoring = try #require(defaults.persistentDomain(forName: suite))
    #expect(Set(afterRestoring.keys) == [DefaultsKey.askedToLaunchAtLogin])
    #expect(!FirstLaunch.asksToLaunchAtLogin(savedKeys: afterRestoring.keys, launchedByLink: false,
                                             launchesAtLogin: false))
    // The note isn't a setting, so it leaves Restore Defaults with nothing to restore.
    #expect(DefaultsKey.customSettings(in: defaults, domain: suite).isEmpty)
}
