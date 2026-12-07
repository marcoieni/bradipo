import BradipoCore
import Foundation
import Testing
@testable import bradipo

@Test func aFreshInstallAsksOnItsFirstLaunchAndNeverAgain() {
    let first = FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: false, launchesAtLogin: false,
                                          runsFromReadOnlyVolume: false)
    #expect(first == FirstLaunch.LoginQuestion(asksNow: true, asksLater: true))

    // The question saved false as it showed.
    let second = FirstLaunch.loginQuestion(saved: false, usedBefore: false, launchedByLink: false,
                                           launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(!second.asksNow)
}

@MainActor @Test func aFreshInstallThatALinkLaunchedAsksOnTheNextLaunchWithoutOne() {
    let first = FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: true, launchesAtLogin: false,
                                          runsFromReadOnlyVolume: false)
    #expect(first == FirstLaunch.LoginQuestion(asksNow: false, asksLater: true))

    // The link paused reminders, which saved the pause's end, so bradipo has been used now. What the first launch
    // decided still holds.
    let second = FirstLaunch.loginQuestion(
        saved: first.asksLater,
        usedBefore: DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.pauseEnd, DefaultsKey.asksToLaunchAtLogin]),
        launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(second.asksNow)
}

@MainActor @Test func someoneWhoUsedBradipoBeforeIsNeverAsked() {
    // An earlier version saved a pause that has ended since. This launch clears it, and saves nothing else of its own.
    let first = FirstLaunch.loginQuestion(saved: nil,
                                          usedBefore: DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.pauseEnd]),
                                          launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(first == FirstLaunch.LoginQuestion(asksNow: false, asksLater: false))

    let second = FirstLaunch.loginQuestion(
        saved: first.asksLater,
        usedBefore: DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.asksToLaunchAtLogin]),
        launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(!second.asksNow)
}

@MainActor @Test func onlyBradiposOwnKeysShowThatItRanBefore() {
    // System Settings can save a language chosen for an app, or a keyboard shortcut for its menu items, before the app
    // has ever run.
    #expect(!DefaultsKey.showEarlierUse(savedKeys: ["AppleLanguages", "NSUserKeyEquivalents"]))
    // Earlier versions save these without a setting changed: a pause, and the history once a break ends.
    #expect(DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.pauseEnd]))
    #expect(DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.breakHistory]))
    #expect(DefaultsKey.showEarlierUse(savedKeys: ["NSUserKeyEquivalents", DefaultsKey.workSeconds]))
}

@Test func aCopyOnADiskImageLeavesTheQuestionToTheCopyInApplications() {
    let fromDiskImage = FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: false,
                                                  launchesAtLogin: false, runsFromReadOnlyVolume: true)
    #expect(fromDiskImage == FirstLaunch.LoginQuestion(asksNow: false, asksLater: nil))

    // It saved nothing, so the installed copy decides as on a first launch.
    let installed = FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: false,
                                              launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(installed.asksNow)
}

@Test func aLoginItemThatIsOnAlreadyIsNotAskedAbout() {
    // As after deleting bradipo's preferences while Launch at login was on.
    #expect(FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: false, launchesAtLogin: true,
                                      runsFromReadOnlyVolume: false)
            == FirstLaunch.LoginQuestion(asksNow: false, asksLater: false))
}

@MainActor @Test func restoreDefaultsKeepsBradipoFromAskingAgain() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    defaults.set(false, forKey: DefaultsKey.asksToLaunchAtLogin)

    // Restore Defaults turns Launch at login off, and someone who chose it did so in Settings, by the switch.
    defaults.set(123, forKey: DefaultsKey.workSeconds)
    DefaultsKey.restoreSettings(in: defaults)
    #expect(defaults.object(forKey: DefaultsKey.asksToLaunchAtLogin) as? Bool == false)
    // It isn't a setting, so it leaves Restore Defaults with nothing to restore.
    #expect(DefaultsKey.customSettings(in: defaults, domain: suite).isEmpty)
}
