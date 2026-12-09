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

@MainActor @Test func quittingSavesALengthStillBeingTyped() throws {
    let (defaults, suite) = try registeredDefaults()
    defer { defaults.removePersistentDomain(forName: suite) }
    var applied = 0
    // The work interval starts at 20 minutes, which the fields show as Custom is chosen.
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 20 * 60)
    let picker = DurationPicker(setting: .workInterval, key: DefaultsKey.workSeconds, presets: [20 * 60],
                                editing: DurationDraft(20 * 60), apply: { applied += 1 })
    // The row is in a window, as in Settings, so that its fields can take the keyboard. The window never comes on
    // screen.
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 200), styleMask: [.titled],
                          backing: .buffered, defer: false)
    window.contentView = NSHostingView(rootView: Form { picker }.formStyle(.grouped).defaultAppStorage(defaults))
    // Laying the window out puts the fields in it now, rather than in a later update.
    window.contentView?.layoutSubtreeIfNeeded()
    let fields = try #require(window.contentView?.textFields)
    try #require(fields.map(\.stringValue) == ["20", "0"])

    // The minutes field takes the keyboard, which the row gives it on its own a moment after it appears. Its text is
    // then edited by the window's field editor, which types as the keyboard does.
    #expect(window.makeFirstResponder(fields[0]))
    let editor = try #require(window.firstResponder as? NSTextView)
    editor.selectAll(nil)
    editor.insertText("37", replacementRange: editor.selectedRange())
    #expect(editor.string == "37")
    // Typing saves nothing until Return, or until the keyboard leaves the fields.
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 20 * 60)

    // AppKit posts this as bradipo quits, before it closes the windows. Posting it doesn't quit the test run.
    NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: NSApplication.shared)
    // The length is saved by the time the notification has gone round, rather than in a later update: bradipo exits
    // right after it.
    #expect(defaults.integer(forKey: DefaultsKey.workSeconds) == 37 * 60)
    #expect(applied == 1)
}
