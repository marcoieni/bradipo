import AppKit
import BradipoCore

/// The countdown and its pause, resume, and restart controls.
@MainActor
final class TimerMenuHeader: NSMenuItem {
    private let countdown = NSTextField(labelWithString: "")
    private let toggle = TimerMenuButton()
    private let toggleShortcut: NSMenuItem
    private let restartShortcut: NSMenuItem

    init(target: AnyObject, togglePause: Selector, restart: Selector) {
        toggleShortcut = NSMenuItem(title: "", action: togglePause, keyEquivalent: "p")
        restartShortcut = NSMenuItem(title: "", action: restart, keyEquivalent: "r")
        super.init(title: "", action: nil, keyEquivalent: "")
        // Arrow keys skip the header and reach the status submenu. Its custom view's buttons take clicks themselves.
        isEnabled = false
        countdown.font = .monospacedDigitSystemFont(ofSize: 26, weight: .semibold)
        countdown.textColor = .labelColor

        let reset = TimerMenuButton()
        for (button, shortcut) in [(toggle, toggleShortcut), (reset, restartShortcut)] {
            button.bezelStyle = .circular
            button.title = ""
            button.imagePosition = .imageOnly
            button.target = target
            button.action = shortcut.action
            // While tracking a popup, AppKit matches shortcuts on its menu items. The buttons show them in tooltips.
            shortcut.target = target
            shortcut.isHidden = true
            shortcut.allowsKeyEquivalentWhenHidden = true
        }
        setSymbol("arrow.counterclockwise", title: String(bradipo: "Restart Timer"), shortcut: restartShortcut, on: reset)

        let row = NSStackView(frame: NSRect(x: 0, y: 0, width: 204, height: 46))
        // A custom menu view can inherit the Mac's direction when only bradipo uses a right-to-left language.
        row.userInterfaceLayoutDirection = NSApp.userInterfaceLayoutDirection
        row.autoresizingMask = [.width]
        row.edgeInsets = NSEdgeInsets(top: 4, left: 14, bottom: 2, right: 12)
        row.spacing = 6
        row.setViews([countdown], in: .leading)
        row.setViews([toggle, reset], in: .trailing)
        view = row
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func add(to menu: NSMenu) {
        menu.addItem(self)
        menu.addItem(toggleShortcut)
        menu.addItem(restartShortcut)
    }

    func update(timer: BreakTimer, text: StatusText) {
        countdown.stringValue = timer.formattedRemainingTime
        countdown.setAccessibilityLabel(text.accessibilityLabel)
        title = text.accessibilityLabel
        let paused = timer.isManuallyPaused
        let action = String(bradipo: paused ? "Resume Reminders" : "Pause Reminders")
        if toggleShortcut.title != action {
            setSymbol(paused ? "play.fill" : "pause.fill", title: action, shortcut: toggleShortcut, on: toggle)
        }
        toggle.isEnabled = timer.phase == .working
        toggleShortcut.isEnabled = toggle.isEnabled
    }

    private func setSymbol(_ symbol: String, title: String, shortcut: NSMenuItem, on button: NSButton) {
        shortcut.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.toolTip = "\(title) (⌘\(shortcut.keyEquivalent.uppercased()))"
        button.setAccessibilityLabel(title)
    }
}

/// A press begun on the status item reaches a button by dragging, without sending it a mouse-down.
private final class TimerMenuButton: NSButton {
    override func mouseUp(with event: NSEvent) {
        guard isEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) else {
            super.mouseUp(with: event)
            return
        }
        // NSButton already tracks ordinary clicks inside mouseDown. This release came from menu tracking.
        performClick(nil)
    }
}
