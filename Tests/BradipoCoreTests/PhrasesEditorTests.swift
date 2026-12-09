import AppKit
import BradipoCore
import SwiftUI
import Testing
@testable import bradipo

/// A text field and then the row of `setting`, as Settings shows them, in a window that never comes on screen. The
/// rows read and save the settings in `defaults`, so the tests don't change the ones of the app running them.
@MainActor private func window(showing setting: Setting, defaults: UserDefaults) -> NSWindow {
    _ = NSApplication.shared
    let host = SettingsHost(
        overlay: BreakOverlay(onEndBreak: {}, onSnoozeBreak: { _ in }, onMoveCountdown: { _ in }, onRestart: {}),
        login: LoginItem(), updater: Updater(), ignoredApps: .constant([:]), appsHoldingBreaks: .constant([:]),
        history: BreakHistoryStore(defaults: defaults, notifications: NotificationCenter()),
        apply: {}, restoreDefaults: {}, didClose: {})
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 500), styleMask: [.titled],
                          backing: .buffered, defer: false)
    window.contentView = NSHostingView(rootView: Form {
        TextField("Field", text: .constant(""))
        SettingRow(setting: setting, host: host)
    }.defaultAppStorage(defaults))
    settle(window)
    return window
}

/// Lets SwiftUI make the views and save what was typed, which it does in later turns of the run loop.
@MainActor private func settle(_ window: NSWindow) {
    window.contentView?.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
}

/// Puts the keyboard in the window's text field.
@MainActor private func focusField(in window: NSWindow) throws {
    let content = try #require(window.contentView)
    let field = try #require(subviews(of: content).first { $0 is NSTextField })
    #expect(window.makeFirstResponder(field))
}

@MainActor private func subviews(of view: NSView) -> [NSView] {
    view.subviews + view.subviews.flatMap(subviews(of:))
}

/// Sends the key that types `characters` to whatever has the keyboard, as the window does with a key pressed.
@MainActor private func press(_ characters: String, keyCode: UInt16 = 0, in window: NSWindow) throws {
    let key = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                            windowNumber: window.windowNumber, context: nil, characters: characters,
                                            charactersIgnoringModifiers: characters, isARepeat: false,
                                            keyCode: keyCode))
    window.sendEvent(key)
    settle(window)
}

@MainActor private func pressTab(in window: NSWindow) throws {
    try press("\t", keyCode: 48, in: window)
}

@MainActor @Test func tabFromTheControlBeforeAPhraseListTypesInTheList() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("Seed", forKey: DefaultsKey.shortBreakPhrases)
    let window = window(showing: .shortBreakPhrases, defaults: defaults)

    // With the banner on, the list is the next stop after the field, and what's typed there is saved. The tests below
    // press the same keys with the list greyed out.
    try focusField(in: window)
    try pressTab(in: window)
    try press("K", in: window)
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "SeedK")
}

@MainActor @Test func theShortBreaksPhrasesTakeNoTypingWhileTheBannerIsOff() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: DefaultsKey.showBreakBanner)
    defaults.set("Seed", forKey: DefaultsKey.shortBreakPhrases)
    let window = window(showing: .shortBreakPhrases, defaults: defaults)

    // Tab passes over the greyed-out list, so the key goes elsewhere, here back to the field.
    try focusField(in: window)
    try pressTab(in: window)
    try press("K", in: window)
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "Seed")
}

@MainActor @Test func theLongBreaksPhrasesTakeNoTypingWhileTheBannerIsOff() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: DefaultsKey.showBreakBanner)
    defaults.set("Seed", forKey: DefaultsKey.longBreakPhrases)
    let window = window(showing: .longBreakPhrases, defaults: defaults)

    try focusField(in: window)
    try pressTab(in: window)
    try press("K", in: window)
    #expect(defaults.string(forKey: DefaultsKey.longBreakPhrases) == "Seed")
}

@MainActor @Test func theLongBreaksPhrasesTakeNoTypingWhileLongBreaksAreOff() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: DefaultsKey.longBreaksEnabled)
    defaults.set("Seed", forKey: DefaultsKey.longBreakPhrases)
    let window = window(showing: .longBreakPhrases, defaults: defaults)

    // The row's link to the long breaks' switch stays on, and with keyboard navigation on in System Settings, Tab
    // stops there first, so a second Tab and key would reach the list if Tab still went to it.
    try focusField(in: window)
    try pressTab(in: window)
    try press("K", in: window)
    try pressTab(in: window)
    try press("K", in: window)
    #expect(defaults.string(forKey: DefaultsKey.longBreakPhrases) == "Seed")
}

@MainActor @Test func aPhraseListThatGreysOutWithTheKeyboardInItTakesNoMoreTyping() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("Seed", forKey: DefaultsKey.shortBreakPhrases)
    let window = window(showing: .shortBreakPhrases, defaults: defaults)
    try focusField(in: window)
    try pressTab(in: window)
    try press("K", in: window)
    // The keyboard is in the list.
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "SeedK")

    // As when the banner's switch, above the lists, is turned off without taking the keyboard.
    defaults.set(false, forKey: DefaultsKey.showBreakBanner)
    settle(window)
    try press("L", in: window)
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "SeedK")
}
