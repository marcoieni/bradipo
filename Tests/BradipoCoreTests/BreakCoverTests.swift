import AppKit
import Carbon.HIToolbox
import Testing
@testable import bradipo

/// A panel that's never put on screen, so that a test doesn't cover the Mac it runs on.
@MainActor private func panel(_ role: ReminderPanel.Role) -> ReminderPanel {
    ReminderPanel(content: NSView(), frame: NSRect(x: 0, y: 0, width: 100, height: 100), role: role)
}

private func keyDown(_ keyCode: Int, _ modifiers: NSEvent.ModifierFlags = [], isRepeat: Bool = false) throws -> NSEvent {
    try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                                  windowNumber: 0, context: nil, characters: "", charactersIgnoringModifiers: "",
                                  isARepeat: isRepeat, keyCode: UInt16(keyCode)))
}

/// The menu bar is the way out of a break whatever else happens, so nothing of bradipo's may cover it.
@MainActor @Test func theCoverHidesTheDockButNotTheMenuBar() {
    let cover = panel(.cover).level
    #expect(cover.rawValue > Int(CGWindowLevelForKey(.dockWindow)))
    for level in [NSWindow.Level.normal, .floating, .modalPanel, .statusBar] {
        let raised = NSWindow.Level.aboveBreakCover(level)
        #expect(raised > cover && raised < .mainMenu)
    }
    // The banner, which floats, stays above Settings, a normal window.
    #expect(NSWindow.Level.aboveBreakCover(.floating) > .aboveBreakCover(.normal))
}

@MainActor @Test func aWindowIsRaisedAgainAfterItsLevelIsResetAndGoesBackToItsFirstOne() {
    var raised = RaisedWindows()
    let window = NSWindow()
    window.level = .modalPanel
    raised.raise(window)
    #expect(window.level > .breakCover)
    // As `runModal()` does to a window that already has the keyboard.
    window.level = .floating
    raised.raise(window)
    #expect(window.level > .breakCover)
    raised.raise(window)

    raised.lower()
    #expect(window.level == .modalPanel)
    // The next break finds nothing of this one.
    window.level = .normal
    raised.lower()
    #expect(window.level == .normal)
}

/// AppKit gives a sheet the level of its window and keeps it so. If the raised level were noted as the sheet's own, the
/// sheet would stay above every app after the break.
@MainActor @Test func aSheetOnARaisedWindowGoesBackWithIt() {
    var raised = RaisedWindows()
    let (window, sheet) = (NSWindow(), NSWindow())
    raised.raise(window)
    sheet.level = window.level
    raised.raise(sheet)
    // As AppKit does once its window is lowered.
    sheet.level = .normal
    raised.lower()
    #expect(window.level == .normal)
    #expect(sheet.level == .normal)
}

/// A click on a cover must not reach the app under it, while one on the glow must.
@MainActor @Test func theCoverTakesTheClicksAndTheGlowDoesNot() {
    #expect(!panel(.cover).ignoresMouseEvents)
    #expect(panel(.glow).ignoresMouseEvents)
}

@MainActor @Test func onlyABannerOverACoverCanTakeTheKeyboard() {
    for role in [ReminderPanel.Role.glow, .cover, .banner] { #expect(!panel(role).canBecomeKey) }
    let banner = panel(.banner)
    banner.takesKeyboard = true
    #expect(banner.canBecomeKey)
    #expect(!banner.canBecomeMain)
}

@MainActor @Test func escStopsTheBreakAndOtherKeysDoNothing() throws {
    let banner = panel(.banner)
    banner.takesKeyboard = true
    var stops = 0
    banner.onEscape = { stops += 1 }

    for key in [kVK_ANSI_A, kVK_Space, kVK_Return, kVK_Tab] { banner.sendEvent(try keyDown(key)) }
    // Held since before the banner took the keyboard, and so meant for the app that had it.
    banner.sendEvent(try keyDown(kVK_Escape, isRepeat: true))
    banner.sendEvent(try keyDown(kVK_Escape, .option))
    // Command-Q would otherwise go on to the main menu and quit bradipo with its Settings open.
    #expect(banner.performKeyEquivalent(with: try keyDown(kVK_ANSI_Q, .command)))
    #expect(stops == 0)

    banner.sendEvent(try keyDown(kVK_Escape))
    #expect(stops == 1)
}

@MainActor @Test func aBannerWithoutACoverLeavesShortcutsAlone() throws {
    #expect(!panel(.banner).performKeyEquivalent(with: try keyDown(kVK_ANSI_Q, .command)))
}

/// Without the banner, a cover would have no phrase, time left, or button to stop the break.
@MainActor @Test func aCoverShowsTheBannerEvenWhenItsSwitchIsOff() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    let overlay = BreakOverlay(defaults: defaults, onEndBreak: {}, onSnoozeBreak: { _ in }, onMoveCountdown: { _ in },
                               onRestart: {})
    defaults.set(false, forKey: DefaultsKey.showBreakBanner)
    #expect(!overlay.showsBanner)
    defaults.set(true, forKey: DefaultsKey.coverScreen)
    #expect(overlay.showsBanner)
}
