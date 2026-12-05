import AppKit
import BradipoCore

/// The countdown and its pause, resume, and restart controls.
@MainActor
final class TimerMenuHeader: NSMenuItem, NSMenuDelegate {
    let pauseDurations = NSMenu()
    private let countdown = NSTextField(labelWithString: "")
    private let status = NSTextField(labelWithString: "")
    private let statusLine = NSMenuItem.sectionHeader(title: "")
    private let toggle = TimerMenuButton()
    private let durations = TimerMenuButton()
    private let split = PauseButtonGroup()
    private let toggleShortcut: NSMenuItem
    private let restartShortcut: NSMenuItem

    init(target: AnyObject, togglePause: Selector, restart: Selector) {
        toggleShortcut = NSMenuItem(title: "", action: togglePause, keyEquivalent: "p")
        restartShortcut = NSMenuItem(title: "", action: restart, keyEquivalent: "r")
        let menuTitle = String(bradipo: "Pause duration")
        super.init(title: menuTitle, action: nil, keyEquivalent: "")
        submenu = pauseDurations
        pauseDurations.delegate = self
        countdown.font = .monospacedDigitSystemFont(ofSize: 26, weight: .semibold)
        countdown.textColor = .labelColor

        let reset = TimerMenuButton()
        reset.bezelStyle = .circular
        for (button, shortcut) in [(toggle, toggleShortcut), (reset, restartShortcut)] {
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

        durations.title = ""
        durations.imagePosition = .imageOnly
        durations.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
        durations.symbolConfiguration = .init(pointSize: 10, weight: .semibold)
        durations.toolTip = menuTitle
        durations.setAccessibilityRole(.menuButton)
        durations.setAccessibilityLabel(menuTitle)
        durations.target = self
        durations.action = #selector(openDurations)
        toggle.isBordered = false
        durations.isBordered = false
        let divider = NSBox()
        divider.boxType = .separator
        divider.setAccessibilityElement(false)
        split.spacing = 0
        split.setViews([toggle, divider, durations], in: .leading)
        NSLayoutConstraint.activate([
            split.widthAnchor.constraint(equalToConstant: 51),
            split.heightAnchor.constraint(equalToConstant: 24),
            toggle.widthAnchor.constraint(equalToConstant: 28),
            durations.widthAnchor.constraint(equalToConstant: 22),
            toggle.heightAnchor.constraint(equalTo: split.heightAnchor),
            durations.heightAnchor.constraint(equalTo: split.heightAnchor),
            divider.widthAnchor.constraint(equalToConstant: 1),
            divider.heightAnchor.constraint(equalToConstant: 14),
        ])

        let row = NSStackView(frame: NSRect(x: 0, y: 0, width: 204, height: 46))
        // A custom menu view can inherit the Mac's direction when only bradipo uses a right-to-left language.
        row.userInterfaceLayoutDirection = NSApp.userInterfaceLayoutDirection
        split.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        row.autoresizingMask = [.width]
        row.edgeInsets = NSEdgeInsets(top: 4, left: 14, bottom: 2, right: 12)
        row.spacing = 8
        row.setViews([countdown], in: .leading)
        row.setViews([split, reset], in: .trailing)
        view = row

        // A section header's small, dim text is hard to read for information such as the end of a pause. The menu's
        // text size keeps it readable, and the secondary color of the items' subtitles shows it isn't an action.
        let statusRow = NSStackView()
        statusRow.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        statusRow.autoresizingMask = [.width]
        statusRow.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 4, right: 14)
        status.textColor = .secondaryLabelColor
        statusRow.setViews([status], in: .leading)
        statusLine.view = statusRow
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func add(to menu: NSMenu) {
        menu.addItem(self)
        menu.addItem(toggleShortcut)
        menu.addItem(restartShortcut)
        menu.addItem(statusLine)
    }

    // A native submenu opens automatically on hovering anywhere in its item's frame. During pointer
    // tracking let the three buttons handle the row instead. AppKit queries the item again for a key,
    // so the submenu also opens with Right (Left in RTL) after the pointer has highlighted the header.
    override var submenu: NSMenu? {
        get {
            if Thread.isMainThread, MainActor.assumeIsolated({ [split] in split.suppressesSubmenu }) { return nil }
            return super.submenu
        }
        set { super.submenu = newValue }
    }

    func willHighlight(_ highlighted: Bool) {
        split.showsMenuFocus = highlighted && NSApp.currentEvent?.type == .keyDown
        if !highlighted { split.presentingChoices = false }
    }

    func menuDidClose(_ menu: NSMenu) {
        // A submenu opened by mouse can return keyboard focus to the header when the user presses Left.
        split.presentingChoices = false
        let event = NSApp.currentEvent?.type
        if self.menu?.highlightedItem === self, event == .keyDown || event == .keyUp {
            split.showsMenuFocus = true
        }
    }

    @objc private func openDurations() {
        guard view?.window != nil else { return }
        _ = accessibilityPerformShowMenu()
    }

    override func accessibilityPerformShowMenu() -> Bool {
        guard Thread.isMainThread, isEnabled else { return false }
        MainActor.assumeIsolated { [split] in split.presentingChoices = true }
        // AppKit selects the first choice in the same tracking session. It returns false for this
        // custom-view item even when it opens the submenu.
        _ = super.accessibilityPerformPress()
        return true
    }

    override func accessibilityPerformPress() -> Bool {
        accessibilityPerformShowMenu()
    }

    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        if selector == #selector(accessibilityPerformShowMenu) || selector == #selector(accessibilityPerformPress) {
            return isEnabled
        }
        return super.isAccessibilitySelectorAllowed(selector)
    }

    func update(timer: BreakTimer, text: StatusText) {
        countdown.stringValue = timer.formattedRemainingTime
        // The first break action names the upcoming break. Keep the extra row for breaks, snoozes and holds.
        let hideStatus = timer.phase == .working && timer.pauseReason == nil && !timer.isSnoozed
        if !hideStatus, status.stringValue != text.statusLine {
            status.stringValue = text.statusLine
            statusLine.title = text.statusLine
            // A long translated status can be wider than every command in the menu.
            statusLine.view?.setFrameSize(NSSize(width: ceil(status.intrinsicContentSize.width) + 28,
                                                 height: ceil(status.intrinsicContentSize.height) + 4))
        }
        if statusLine.isHidden != hideStatus { statusLine.isHidden = hideStatus }
        countdown.setAccessibilityLabel(text.accessibilityLabel)
        setAccessibilityHelp(text.accessibilityLabel)
        let paused = timer.isManuallyPaused
        let action = String(bradipo: paused ? "Resume Reminders" : "Pause Reminders")
        if toggleShortcut.title != action {
            setSymbol(paused ? "play.fill" : "pause.fill", title: action, shortcut: toggleShortcut, on: toggle)
        }
        let canPause = timer.phase == .working
        if isEnabled != canPause {
            isEnabled = canPause
            split.showsMenuFocus = false
        }
        toggle.isEnabled = canPause
        durations.isEnabled = canPause
        toggleShortcut.isEnabled = canPause
    }

    private func setSymbol(_ symbol: String, title: String, shortcut: NSMenuItem, on button: NSButton) {
        shortcut.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.toolTip = "\(title) (⌘\(shortcut.keyEquivalent.uppercased()))"
        button.setAccessibilityLabel(title)
    }
}

private final class PauseButtonGroup: NSStackView {
    var presentingChoices = false
    var suppressesSubmenu: Bool {
        guard !presentingChoices, window != nil else { return false }
        switch NSApp.currentEvent?.type {
        case .mouseMoved, .mouseEntered, .leftMouseDown, .leftMouseDragged, .rightMouseDown, .rightMouseDragged:
            return true
        default: return false
        }
    }

    var showsMenuFocus = false {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: bounds.height / 2,
                                yRadius: bounds.height / 2)
        NSColor.quaternaryLabelColor.setFill()
        path.fill()
        if showsMenuFocus {
            NSColor.keyboardFocusIndicatorColor.setStroke()
            path.lineWidth = 2
            path.stroke()
        }
        super.draw(dirtyRect)
    }
}

/// A press begun on the status item reaches a button by dragging, without sending it a mouse-down.
private final class TimerMenuButton: NSButton {
    override func mouseUp(with event: NSEvent) {
        guard isEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) else {
            super.mouseUp(with: event)
            return
        }
        // NSButton tracks an ordinary click inside mouseDown. On a drag from the status item, let AppKit
        // finish the release and clear the row highlight before the chevron opens its submenu.
        perform(#selector(performClick(_:)), with: nil, afterDelay: 0, inModes: [.eventTracking, .default])
    }
}
