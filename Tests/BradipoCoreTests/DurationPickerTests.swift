import AppKit
import BradipoCore
import SwiftUI
import Testing
@testable import bradipo

private extension NSView {
    /// The text fields in the view, in the order of its subviews.
    var textFields: [NSTextField] {
        subviews.flatMap { subview in (subview as? NSTextField).map { [$0] } ?? subview.textFields }
    }
}

/// The work interval's row with its fields open, as after choosing Custom, showing the 20 minutes saved.
@MainActor private func workIntervalBeingEdited(apply: @escaping () -> Void) -> DurationPicker {
    DurationPicker(setting: .workInterval, key: DefaultsKey.workSeconds, presets: [20 * 60],
                   editing: DurationDraft(20 * 60), apply: apply)
}

/// Shows `row` in `window` and gives its first field the keyboard, which the row gives it on its own a moment after it
/// appears. Returns the window's field editor, which edits the field's text as the keyboard does. The window never
/// comes on screen.
@MainActor private func editFirstField(of row: some View, in window: NSWindow, defaults: UserDefaults) throws
    -> NSTextView {
    window.contentView = NSHostingView(rootView: Form { row }.formStyle(.grouped).defaultAppStorage(defaults))
    // Laying the window out puts the fields in it now, rather than in a later update.
    window.contentView?.layoutSubtreeIfNeeded()
    let fields = try #require(window.contentView?.textFields)
    try #require(fields.map(\.stringValue) == ["20", "0"])
    #expect(window.makeFirstResponder(fields[0]))
    return try #require(window.firstResponder as? NSTextView)
}

/// Posts what AppKit posts as bradipo quits, before it closes the windows. Posting it doesn't quit the test run.
@MainActor private func postQuitting() {
    NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: NSApplication.shared)
}

@MainActor @Test func quittingSavesALengthStillBeingTypedWithoutApplyingIt() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 20 * 60)
    var applied = 0
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 200), styleMask: [.titled],
                          backing: .buffered, defer: false)
    let editor = try editFirstField(of: workIntervalBeingEdited { applied += 1 }, in: window, defaults: defaults)
    editor.selectAll(nil)
    editor.insertText("37", replacementRange: editor.selectedRange())
    #expect(editor.string == "37")
    // Typing saves nothing until Return, or until the keyboard leaves the fields.
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 20 * 60)

    postQuitting()
    // The length is saved by the time the notification has gone round, rather than in a later update: bradipo exits
    // right after it.
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 37 * 60)
    // It isn't applied, as bradipo is going: applying ticks the timer, which could start a break that's due.
    #expect(applied == 0)
}

@MainActor @Test func quittingSavesDigitsThatAnInputMethodIsStillComposing() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    // Settings' own window, as bradipo makes it but with nothing behind its controls, since bradipo ends the edit in
    // the window it finds as Settings when it quits.
    let window = SettingsWindow(host: SettingsHost(
        overlay: BreakOverlay(defaults: defaults, onEndBreak: {}, onSnoozeBreak: { _ in }, onMoveCountdown: { _ in },
                              onRestart: {}),
        login: LoginItem(), updater: Updater(), ignoredApps: .constant([:]), appsHoldingBreaks: .constant([:]),
        history: BreakHistoryStore(defaults: defaults), apply: {}, restoreDefaults: {}, didClose: {}))
    // Unnamed, so that AppKit saves no frame for it in the test run's own defaults.
    window.setFrameAutosaveName("")
    window.contentViewController = nil
    // Ending the edit to confirm the digits mustn't apply them either.
    let row = workIntervalBeingEdited { Issue.record("Applied a length while bradipo quits") }
    let editor = try editFirstField(of: row, in: window, defaults: defaults)
    editor.selectAll(nil)
    // A Japanese input method shows "３７" as marked text until the person confirms it, and the field doesn't hold the
    // text before then.
    editor.setMarkedText("３７", selectedRange: NSRange(location: 2, length: 0), replacementRange: editor.selectedRange())
    #expect(editor.hasMarkedText())

    postQuitting()
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 37 * 60)
}
