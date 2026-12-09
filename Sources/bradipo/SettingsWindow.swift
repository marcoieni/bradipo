import AppKit
import SwiftUI

/// What the settings window needs from the running app, which owns the timer and the break overlay.
@MainActor
struct SettingsHost {
    let overlay: BreakOverlay
    let login: LoginItem
    let updater: Updater
    /// The apps whose microphone use doesn't hold breaks, as names by identifier.
    let ignoredApps: Binding<[String: String]>
    /// The apps that hold a due break while they're in front, as names by identifier.
    let appsHoldingBreaks: Binding<[String: String]>
    /// The history of breaks, whose days the History section lists as they change.
    let history: BreakHistoryStore
    /// Call after saving a change, so the timer and a break on screen pick it up.
    let apply: () -> Void
    let restoreDefaults: () -> Void
    /// Call once Settings has closed, so the app that was in front before bradipo gets the keyboard back.
    let didClose: () -> Void
}

@MainActor
final class SettingsWindow: NSWindow {
    /// AppKit saves the window's frame in the app's defaults under this name, as `NSWindow Frame Settings`.
    static let frameName: NSWindow.FrameAutosaveName = "Settings"
    /// Where a preview of a break shows, which closing the window ends.
    private let overlay: BreakOverlay
    private let didClose: () -> Void

    init(host: SettingsHost) {
        overlay = host.overlay
        didClose = host.didClose
        super.init(contentRect: .zero, styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: true)
        isReleasedWhenClosed = false
        let content = NSHostingController(rootView: SettingsView(host: host))
        // Lets the split view put the section's title and the sidebar into the title bar, as in a SwiftUI scene.
        content.sceneBridgingOptions = [.title, .toolbars]
        contentViewController = content
        // The hosting controller sizes the window later, which would leave it centered by its corner.
        setContentSize(content.view.fittingSize)
        center()
        // Someone who resizes or moves Settings finds it that way after quitting too. AppKit saves the frame in the
        // app's defaults each time it changes, and naming the window puts a saved one back in place of the size and
        // position above. Naming it saves nothing, so Settings opens as above until it's first moved or resized.
        setFrameAutosaveName(Self.frameName)
    }

    private var searchField: NSSearchField? { contentView?.firstSubview(of: NSSearchField.self) }

    /// Typing right after Settings opens searches, as in System Settings.
    override func makeKeyAndOrderFront(_ sender: Any?) {
        if !isVisible, let searchField { makeFirstResponder(searchField) }
        super.makeKeyAndOrderFront(sender)
    }

    /// Command-F starts a new search, even if the previous query is still in the field.
    @objc func searchSettings(_ sender: Any?) {
        // The responder chain can reach the main window while a panel has the keyboard.
        guard isKeyWindow, attachedSheet == nil else { return }
        searchField?.selectText(sender)
    }

    /// Command-Q quits from Settings, as from any app's window. The shortcut goes to the window rather than the app
    /// because bradipo can stay the app in front after Settings closes, with no window and with the menu bar showing
    /// another app's menus: when the app that was in front before bradipo has quit since, or there wasn't one.
    /// A Command-Q then is meant for the app whose menus show.
    ///
    /// A field still being edited saves what it shows first, as when Settings closes. Taking the keyboard from it only
    /// asks SwiftUI to save, which it does in a later update, so quitting at once would still drop a custom length
    /// being typed. Quitting waits for that update with a timer, which fires only after the run loop has let SwiftUI
    /// update. A block on the main queue isn't enough: it can run first, as it did after Quit bradipo in bradipo's
    /// menu, which comes here too while Settings is on screen. A field that won't give up the keyboard keeps bradipo
    /// running, with the edit still on screen, rather than quitting without it.
    @objc func quit(_ sender: Any?) {
        guard makeFirstResponder(nil) else { return }
        NSApp.perform(#selector(NSApplication.terminate(_:)), with: sender, afterDelay: 0)
    }

    /// A field still being edited saves what it shows, as when the keyboard leaves it. Otherwise the edit
    /// would stay open in the hidden window and be saved only when Settings opens again. The Colors panel closes
    /// too, which would otherwise stay on screen by itself and pass for a window in use. A preview of a break ends,
    /// whichever section shows: with the banner off, nothing would be left on screen to end it from.
    ///
    /// The undo steps go as well. The window lasts as long as the app, and so would they: a ⌘Z in the search field
    /// days later would put back phrases that were replaced by the original ones before, or apply old typing to
    /// phrases changed since.
    ///
    /// The keyboard goes back to the app that was in front before bradipo only once the window has closed: while
    /// Settings is on screen, it counts as a window that keeps the keyboard.
    override func close() {
        makeFirstResponder(nil)
        undoManager?.removeAllActions()
        NSColorPanel.closeIfCreated()
        overlay.endBreakPreview()
        super.close()
        didClose()
    }
}

extension NSColorPanel {
    /// Closes the Colors panel for Settings or the accent color's well going away. AppKit then only disconnects the
    /// well and leaves the panel, which the whole app shares, open and changing nothing. Settings holds bradipo's only
    /// color well, so the panel is always the well's. It also closes while it's hidden because bradipo isn't in front,
    /// since it would come back as bradipo activates. It isn't created for someone who never opened it.
    static func closeIfCreated() {
        if sharedColorPanelExists { shared.close() }
    }
}

private extension NSView {
    func firstSubview<View: NSView>(of type: View.Type) -> View? {
        subviews.lazy.compactMap { ($0 as? View) ?? $0.firstSubview(of: type) }.first
    }
}
