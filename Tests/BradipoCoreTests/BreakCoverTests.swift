import AppKit
import Testing
@testable import bradipo

/// A panel that's never put on screen, so that a test doesn't cover the Mac it runs on.
@MainActor private func panel(_ role: ReminderPanel.Role) -> ReminderPanel {
    ReminderPanel(content: NSView(), frame: NSRect(x: 0, y: 0, width: 100, height: 100), role: role)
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

/// Settings and a waiting alert are raised each time someone asks for them, whether or not a break covers the screen.
@MainActor @Test func aWindowStaysAtItsLevelWithoutACover() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(true, forKey: DefaultsKey.coverScreen)
    let overlay = BreakOverlay(defaults: defaults, onEndBreak: {}, onSnoozeBreak: { _ in }, onMoveCountdown: { _ in },
                               onRestart: {})
    let window = NSWindow()
    overlay.raise(window)
    #expect(window.level == .normal)
}

/// A click on a cover must not reach the app under it, while one on the glow must.
@MainActor @Test func theCoverTakesTheClicksAndTheGlowDoesNot() {
    #expect(!panel(.cover).ignoresMouseEvents)
    #expect(panel(.glow).ignoresMouseEvents)
}

/// What someone types goes on to the app in front, under a cover too, and is there after the break.
@MainActor @Test func noPanelOfABreakTakesTheKeyboard() {
    for role in [ReminderPanel.Role.glow, .cover, .banner] { #expect(!panel(role).canBecomeKey) }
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
