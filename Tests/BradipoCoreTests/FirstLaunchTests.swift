import BradipoCore
import Foundation
import Testing
@testable import bradipo

@MainActor @Test func aFreshInstallAsksOnItsFirstLaunchAndNeverAgain() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }

    let first = FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: false, launchesAtLogin: false,
                                          runsFromReadOnlyVolume: false)
    #expect(first == FirstLaunch.LoginQuestion(asksNow: true, asksLater: true))
    defaults.set(first.asksLater, forKey: DefaultsKey.asksToLaunchAtLogin)

    // The question showed, which saves that bradipo doesn't ask again, whatever the answer.
    DefaultsKey.stopAskingToLaunchAtLogin(in: defaults)
    let second = FirstLaunch.loginQuestion(
        saved: defaults.object(forKey: DefaultsKey.asksToLaunchAtLogin) as? Bool, usedBefore: false,
        launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: false)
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

@MainActor @Test func aDraggedBannerShowsThatBradipoRanBefore() {
    // Where a banner was dragged on a display, which can be all that an earlier version saved. v0.1.3 and v0.1.4 save
    // it under the display's identifier after this name.
    #expect(DefaultsKey.showEarlierUse(savedKeys: ["breakCardPlacement.37D8832A-2D66-02CA-B9F7-8F30A301B230"]))
    // v0.1.0 to v0.1.2 saved it under an older one.
    #expect(DefaultsKey.showEarlierUse(savedKeys: ["breakCardPosition.37D8832A-2D66-02CA-B9F7-8F30A301B230"]))
}

@MainActor @Test func aMovedSettingsWindowShowsThatBradipoRanBefore() {
    // AppKit saves the window's frame under its autosave name once it's moved or resized.
    #expect(DefaultsKey.showEarlierUse(savedKeys: ["NSWindow Frame Settings"]))
}

@MainActor @Test func aCopyOnADiskImageLeavesTheQuestionToTheCopyInApplications() {
    let fromDiskImage = FirstLaunch.loginQuestion(saved: nil, usedBefore: false, launchedByLink: false,
                                                  launchesAtLogin: false, runsFromReadOnlyVolume: true)
    #expect(fromDiskImage == FirstLaunch.LoginQuestion(asksNow: false, asksLater: true))

    // A break ended while bradipo ran from the disk image, which saved the history, so bradipo has been used now.
    // What the copy on the disk image decided still holds.
    let installed = FirstLaunch.loginQuestion(
        saved: fromDiskImage.asksLater,
        usedBefore: DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.breakHistory, DefaultsKey.asksToLaunchAtLogin]),
        launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(installed.asksNow)
}

@MainActor @Test func someoneWhoUsedBradipoBeforeAndOpensAnUpdateOnADiskImageIsNeverAsked() {
    // The history has only breaks older than a week, which this launch clears.
    let fromDiskImage = FirstLaunch.loginQuestion(
        saved: nil, usedBefore: DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.breakHistory]),
        launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: true)
    #expect(fromDiskImage == FirstLaunch.LoginQuestion(asksNow: false, asksLater: false))

    // The copy in Applications finds nothing else of bradipo's own, and goes by what the disk image's copy decided.
    let installed = FirstLaunch.loginQuestion(
        saved: fromDiskImage.asksLater,
        usedBefore: DefaultsKey.showEarlierUse(savedKeys: [DefaultsKey.asksToLaunchAtLogin]),
        launchedByLink: false, launchesAtLogin: false, runsFromReadOnlyVolume: false)
    #expect(!installed.asksNow)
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
