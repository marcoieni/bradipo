import AppKit
import BradipoCore

/// The countdown and its most frequent actions. The native submenu below it also offers the actions by keyboard.
@MainActor
final class TimerMenuHeader: NSMenuItem {
    private let countdown = NSTextField(labelWithString: "")
    private let toggle = TimerMenuButton()

    init(target: AnyObject, togglePause: Selector, restart: Selector) {
        super.init(title: "", action: nil, keyEquivalent: "")
        // Arrow keys skip the header and reach the status submenu. Its custom view's buttons take clicks themselves.
        isEnabled = false
        countdown.font = .monospacedDigitSystemFont(ofSize: 26, weight: .semibold)
        countdown.textColor = .labelColor

        let reset = TimerMenuButton()
        for button in [toggle, reset] {
            button.bezelStyle = .circular
            button.title = ""
            button.imagePosition = .imageOnly
            button.target = target
        }
        toggle.action = togglePause
        reset.action = restart
        setSymbol("arrow.counterclockwise", title: String(bradipo: "Restart Timer"), on: reset)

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

    func update(timer: BreakTimer, text: StatusText) {
        countdown.stringValue = timer.formattedRemainingTime
        countdown.setAccessibilityLabel(text.accessibilityLabel)
        title = text.accessibilityLabel
        let paused = timer.isManuallyPaused
        let action = String(bradipo: paused ? "Resume Reminders" : "Pause Reminders")
        if toggle.toolTip != action {
            setSymbol(paused ? "play.fill" : "pause.fill", title: action, on: toggle)
        }
        toggle.isEnabled = timer.phase == .working
    }

    private func setSymbol(_ symbol: String, title: String, on button: NSButton) {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.toolTip = title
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
