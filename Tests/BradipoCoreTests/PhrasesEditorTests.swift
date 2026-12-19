import AppKit
import BradipoCore
import SwiftUI
import Testing
@testable import bradipo

/// What's typed in the fixture's text fields.
@MainActor private final class Typed {
    var before = ""
    var after = ""
}

/// The row of `setting` between two text fields, in a form. The row gets its place in the settings window as Settings
/// gives it, so it takes the keyboard for a search result the same way. The form isn't Settings' grouped one, and the
/// row's phrases are read and saved in the defaults the window gets, though its Restore Default button, and the clean-up
/// of a list typed back to the original phrases, still use `UserDefaults.standard`, which these tests leave alone.
private struct Fixture: View {
    let setting: Setting
    let host: SettingsHost
    let typed: Typed
    @FocusState private var focus: SettingsSearch.Place?

    var body: some View {
        Form {
            TextField("Before", text: Binding { typed.before } set: { typed.before = $0 }, prompt: Text("Before"))
            SettingRow(setting: setting, host: host)
                .environment(\.searchFocus, SearchFocus(place: .init(section: setting.section, setting: setting),
                                                        focus: $focus))
            TextField("After", text: Binding { typed.after } set: { typed.after = $0 }, prompt: Text("After"))
        }
    }
}

/// The fixture in a window that never comes on screen, which reads and saves the settings in `defaults`, so the tests
/// don't change the ones of the app running them.
@MainActor private func window(showing setting: Setting, defaults: UserDefaults, typed: Typed) throws -> NSWindow {
    _ = NSApplication.shared
    let host = SettingsHost(
        overlay: BreakOverlay(onEndBreak: {}, onSnoozeBreak: { _ in }, onMoveCountdown: { _ in }, onRestart: {}),
        login: LoginItem(), updater: Updater(), ignoredApps: .constant([:]), appsHoldingBreaks: .constant([:]),
        history: BreakHistoryStore(defaults: defaults, notifications: NotificationCenter()),
        apply: {}, restoreDefaults: {}, didClose: {})
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 600), styleMask: [.titled],
                          backing: .buffered, defer: false)
    window.contentView = NSHostingView(rootView: Fixture(setting: setting, host: host, typed: typed)
        .defaultAppStorage(defaults))
    window.contentView?.layoutSubtreeIfNeeded()
    // SwiftUI makes the row's views in a later turn of the run loop.
    try #require(eventually { field("After", in: window) != nil })
    return window
}

/// Runs the run loop until `done`, for two seconds at most, and says whether it got there. SwiftUI makes views, moves
/// the keyboard and saves what was typed in later turns of the run loop.
@MainActor private func eventually(_ done: () -> Bool) -> Bool {
    let deadline = Date(timeIntervalSinceNow: 2)
    while !done(), Date() < deadline {
        RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
    }
    return done()
}

@MainActor private func subviews(of view: NSView) -> [NSView] {
    view.subviews + view.subviews.flatMap(subviews(of:))
}

/// The fixture's text field with this placeholder.
@MainActor private func field(_ placeholder: String, in window: NSWindow) -> NSTextField? {
    subviews(of: window.contentView ?? NSView()).lazy.compactMap { $0 as? NSTextField }
        .first { $0.isEditable && ($0.placeholderString ?? $0.placeholderAttributedString?.string) == placeholder }
}

/// What has the keyboard: a text field, which hands it to the window's field editor while it's edited, or else the
/// first responder itself, such as a text view.
@MainActor private func keyboard(in window: NSWindow) -> NSResponder? {
    guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else { return window.firstResponder }
    return editor.delegate as? NSTextField
}

/// The enabled list's text view, which takes typing.
@MainActor private func editor(in window: NSWindow) -> NSTextView? {
    subviews(of: window.contentView ?? NSView()).lazy.compactMap { $0 as? NSTextView }
        .first { $0.isEditable && !$0.isFieldEditor }
}

/// Sends the key that types `characters` to whatever has the keyboard, as the window does with a key pressed.
@MainActor private func press(_ characters: String, keyCode: UInt16 = 0, modifiers: NSEvent.ModifierFlags = [],
                              in window: NSWindow) throws {
    let key = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                                            windowNumber: window.windowNumber, context: nil, characters: characters,
                                            charactersIgnoringModifiers: characters, isARepeat: false,
                                            keyCode: keyCode))
    window.sendEvent(key)
}

/// Presses Tab, or Shift-Tab, and fails unless that moves the keyboard to `next`. With keyboard navigation on in System
/// Settings, Tab also stops at the buttons and links on the way, which take no typing, such as the row's link to the
/// long breaks' switch. From one of those, the keyboard has to go on to `next`, so a press that leaves the keyboard
/// where it was, or puts it anywhere else, fails.
@MainActor private func pressTab(backward: Bool = false, to next: NSResponder, in window: NSWindow) throws {
    // The fixture's buttons are the row's. Its Restore Default button stays greyed out, which Tab passes over, as it
    // reads `UserDefaults.standard`, where the tests save no phrases.
    let stops = subviews(of: window.contentView ?? NSView()).filter { ($0 as? NSButton)?.isEnabled == true }
    let atStop = { stops.contains { $0 === keyboard(in: window) } }
    // Shift-Tab arrives as a backtab.
    try press(backward ? "\u{19}" : "\t", keyCode: 48, modifiers: backward ? .shift : [], in: window)
    try #require(eventually { keyboard(in: window) === next || atStop() },
                 "The keyboard went to \(String(describing: keyboard(in: window)))")
    guard atStop() else { return }
    // In the test window, a second Tab from the link leaves the keyboard there, so the test takes the window's next
    // step itself, the one Tab asks the window for.
    if backward { window.selectPreviousKeyView(nil) } else { window.selectNextKeyView(nil) }
    try #require(eventually { keyboard(in: window) === next },
                 "The keyboard went on to \(String(describing: keyboard(in: window)))")
}

@MainActor @Test func thePhraseEditorGrowsFromFourLinesToTen() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    // Blank lines count too, and a return and a line feed together start just one line.
    func height(lines: Int) throws -> CGFloat {
        defaults.set(String(repeating: "\r\n", count: lines - 1), forKey: DefaultsKey.shortBreakPhrases)
        let window = try window(showing: .shortBreakPhrases, defaults: defaults, typed: Typed())
        return try #require(editor(in: window)?.enclosingScrollView?.frame.height)
    }

    let four = try height(lines: 4)
    let five = try height(lines: 5)
    let ten = try height(lines: 10)
    #expect(try height(lines: 1) == four)
    #expect(four < five && five < ten)
    #expect(try height(lines: 100) == ten)
}

@MainActor @Test func tabAndShiftTabGoIntoAPhraseListThatIsntGreyedOut() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("Seed", forKey: DefaultsKey.shortBreakPhrases)
    let typed = Typed()
    let window = try window(showing: .shortBreakPhrases, defaults: defaults, typed: typed)
    let before = try #require(field("Before", in: window)), after = try #require(field("After", in: window))
    let list = try #require(editor(in: window))

    // With the banner on, the list is the stop after the field before it, and the one before the field after it, and
    // what's typed there is saved. The test below presses the same keys with the list greyed out.
    #expect(window.makeFirstResponder(before))
    try pressTab(to: list, in: window)
    try press("K", in: window)
    #expect(eventually { defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "SeedK" })

    #expect(window.makeFirstResponder(after))
    try pressTab(backward: true, to: list, in: window)
    try press("L", in: window)
    #expect(eventually { defaults.string(forKey: DefaultsKey.shortBreakPhrases)?.contains("L") == true })
    #expect(typed.before.isEmpty && typed.after.isEmpty)
}

/// A phrase list greyed out by each switch that can grey it out: the banner's, for either list, and the long breaks',
/// for the long breaks' list, whose row then has a link to that switch.
@MainActor @Test(arguments: [(Setting.shortBreakPhrases, DefaultsKey.showBreakBanner),
                             (.longBreakPhrases, DefaultsKey.showBreakBanner),
                             (.longBreakPhrases, DefaultsKey.longBreaksEnabled)])
func tabAndShiftTabPassOverAGreyedOutPhraseList(setting: Setting, offSwitch: String) throws {
    let phrases = setting == .shortBreakPhrases ? DefaultsKey.shortBreakPhrases : DefaultsKey.longBreakPhrases
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(false, forKey: offSwitch)
    defaults.set("Seed", forKey: phrases)
    let typed = Typed()
    let window = try window(showing: setting, defaults: defaults, typed: typed)
    let before = try #require(field("Before", in: window)), after = try #require(field("After", in: window))

    // Tab from the field before the greyed-out list goes on to the field after it, and the key typed then lands there.
    // While long breaks alone grey the list out, the row's link to their switch stays on, which Tab also stops at with
    // keyboard navigation on.
    #expect(window.makeFirstResponder(before))
    try pressTab(to: after, in: window)
    try press("K", in: window)
    #expect(eventually { typed.after == "K" })

    // Shift-Tab goes back past it the same way.
    try pressTab(backward: true, to: before, in: window)
    try press("L", in: window)
    #expect(eventually { typed.before == "L" })

    // Neither key reached the list.
    #expect(defaults.string(forKey: phrases) == "Seed")
}

@MainActor @Test func aPhraseListThatGreysOutWithTheKeyboardInItGivesUpTheKeyboard() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set("Seed", forKey: DefaultsKey.shortBreakPhrases)
    let typed = Typed()
    let window = try window(showing: .shortBreakPhrases, defaults: defaults, typed: typed)
    let before = try #require(field("Before", in: window))
    let list = try #require(editor(in: window))
    #expect(window.makeFirstResponder(before))
    try pressTab(to: list, in: window)
    try press("K", in: window)
    #expect(eventually { defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "SeedK" })

    // As when the banner's switch, above the lists, is turned off without taking the keyboard. Nothing that takes
    // typing has the keyboard then, so the next key changes nothing. In Settings, the keyboard already left a list that
    // greyed out before it showed its phrases alone, as the editor was made again without its place for search results,
    // which the row has here as there.
    defaults.set(false, forKey: DefaultsKey.showBreakBanner)
    #expect(eventually { window.firstResponder !== list })
    #expect(!(window.firstResponder is NSTextView))
    try press("L", in: window)
    #expect(defaults.string(forKey: DefaultsKey.shortBreakPhrases) == "SeedK")
}
