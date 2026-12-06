import AppKit
import BradipoCore

/// The countdown and its controls: a minute more or less, pause or resume, and restart.
@MainActor
final class TimerMenuHeader: NSMenuItem, NSMenuDelegate {
    let pauseDurations = NSMenu()
    private let countdown = NSTextField(labelWithString: "")
    private let status = NSTextField(labelWithString: "")
    private let statusLine = NSMenuItem.sectionHeader(title: "")
    private let toggle = TimerMenuButton()
    private let durations = TimerMenuButton()
    private let split = PauseButtonGroup()
    private let removeMinute = TimerMenuButton()
    private let addMinute = TimerMenuButton()
    private let row = NSStackView(frame: NSRect(x: 0, y: 0, width: 250, height: 46))
    private let toggleShortcut: NSMenuItem
    private let restartShortcut: NSMenuItem
    private let removeMinuteShortcut: NSMenuItem
    private let addMinuteShortcut: NSMenuItem
    /// ⌘= for ⌘+, which takes Shift on many layouts, as Safari's Zoom In has.
    private let addMinuteUnshiftedShortcut: NSMenuItem
    /// While tracking a popup, AppKit matches shortcuts on its menu items, which are hidden. The buttons show theirs
    /// in tooltips.
    private var shortcuts: [NSMenuItem] {
        [toggleShortcut, restartShortcut, removeMinuteShortcut, addMinuteShortcut, addMinuteUnshiftedShortcut]
    }

    init(target: AnyObject, togglePause: Selector, restart: Selector, addMinute addMinuteAction: Selector,
         removeMinute removeMinuteAction: Selector) {
        toggleShortcut = NSMenuItem(title: "", action: togglePause, keyEquivalent: "p")
        restartShortcut = NSMenuItem(title: "", action: restart, keyEquivalent: "r")
        removeMinuteShortcut = NSMenuItem(title: "", action: removeMinuteAction, keyEquivalent: "-")
        addMinuteShortcut = NSMenuItem(title: "", action: addMinuteAction, keyEquivalent: "+")
        addMinuteUnshiftedShortcut = NSMenuItem(title: "", action: addMinuteAction, keyEquivalent: "=")
        let menuTitle = String(bradipo: "Pause duration")
        super.init(title: menuTitle, action: nil, keyEquivalent: "")
        submenu = pauseDurations
        pauseDurations.delegate = self
        // Accessibility reads the countdown as the item's title, as for the status item but without the app's name
        // (see `StatusText.menuAccessibilityLabel`). The item's own title, Pause duration, names its submenu and stays
        // as its help.
        setAccessibilityHelp(menuTitle)
        // A label's accessibility element is its cell, not the field, so the flag goes on the cell to keep the digits
        // from being a second element. Setting it on the field alone has no effect.
        countdown.cell?.setAccessibilityElement(false)
        countdown.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        countdown.textColor = .labelColor
        // Adding minutes can take a countdown under 10:00 past it, which takes another digit. Keeping room for one
        // keeps the buttons beside the countdown in place, so that clicking + again doesn't land on −.
        let widest = NSTextField(labelWithString: "00:00")
        widest.font = countdown.font
        countdown.widthAnchor.constraint(greaterThanOrEqualToConstant: widest.intrinsicContentSize.width).isActive = true

        let reset = TimerMenuButton()
        for shortcut in shortcuts {
            shortcut.target = target
            shortcut.isHidden = true
            shortcut.allowsKeyEquivalentWhenHidden = true
        }
        for (button, shortcut) in [(toggle, toggleShortcut), (reset, restartShortcut),
                                   (removeMinute, removeMinuteShortcut), (addMinute, addMinuteShortcut)] {
            button.target = target
            button.action = shortcut.action
        }
        setSymbol("arrow.counterclockwise", title: String(bradipo: "Restart Timer"), shortcut: restartShortcut, on: reset)
        setSymbol("minus", title: String(bradipo: "Remove a minute"), shortcut: removeMinuteShortcut, on: removeMinute)
        setSymbol("plus", title: String(bradipo: "Add a minute"), shortcut: addMinuteShortcut, on: addMinute)

        durations.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
        durations.toolTip = menuTitle
        durations.setAccessibilityRole(.menuButton)
        durations.setAccessibilityLabel(menuTitle)
        // The tooltip repeats the label, so, as for the status item, it mustn't be the help too. The other buttons'
        // tooltips add a shortcut, which makes them a useful hint.
        durations.setAccessibilityHelp("")
        durations.target = self
        durations.action = #selector(openDurations)
        split.setButtons(toggle, durations)
        let minutes = ButtonCapsule()
        minutes.setButtons(removeMinute, addMinute)
        let restart = ButtonCapsule()
        restart.setButtons(reset)

        // A custom menu view can inherit the Mac's direction when only bradipo uses a right-to-left language.
        row.userInterfaceLayoutDirection = NSApp.userInterfaceLayoutDirection
        split.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        minutes.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        // The room kept for another digit is on the side of the buttons.
        countdown.alignment = row.userInterfaceLayoutDirection == .rightToLeft ? .right : .left
        row.autoresizingMask = [.width]
        row.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        row.alignment = .centerY
        row.spacing = 8
        row.setViews([countdown, minutes], in: .leading)
        row.setViews([split, restart], in: .trailing)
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
        for shortcut in shortcuts { menu.addItem(shortcut) }
        menu.addItem(statusLine)
    }

    // A native submenu opens automatically on hovering anywhere in its item's frame. During pointer
    // tracking let the buttons handle the row instead. AppKit queries the item again for a key,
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

    // For an item with a submenu, AppKit lists only the submenu, so VoiceOver and Voice Control can't find the buttons
    // beside the countdown. List the row's controls after the submenu, as AppKit does for a custom view without one,
    // such as the status line's.
    override func accessibilityChildren() -> [Any]? {
        let submenu = super.accessibilityChildren() ?? []
        guard Thread.isMainThread else { return submenu }
        // AppKit asks on the main thread, and the elements only go back to it.
        nonisolated(unsafe) var controls: [Any] = []
        MainActor.assumeIsolated { [row] in controls = row.accessibilityChildren() ?? [] }
        return submenu + controls
    }

    // For an item with a submenu, AppKit answers with the item anywhere in its row, whose actions only open the
    // submenu. Answer with the control under the point instead, as for a custom view without a submenu.
    override func accessibilityHitTest(_ point: NSPoint) -> Any? {
        guard Thread.isMainThread else { return super.accessibilityHitTest(point) }
        let control = MainActor.assumeIsolated { [row] () -> NSView? in
            guard let window = row.window, let superview = row.superview,
                  let view = row.hitTest(superview.convert(window.convertPoint(fromScreen: point), from: nil)),
                  view !== row else { return nil }
            return view
        }
        return control?.accessibilityHitTest(point) ?? super.accessibilityHitTest(point)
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
        setAccessibilityTitle(text.menuAccessibilityLabel)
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
        removeMinute.isEnabled = timer.canMoveCountdown(by: -BreakTimer.countdownStep)
        addMinute.isEnabled = timer.canMoveCountdown(by: BreakTimer.countdownStep)
        removeMinuteShortcut.isEnabled = removeMinute.isEnabled
        addMinuteShortcut.isEnabled = addMinute.isEnabled
        addMinuteUnshiftedShortcut.isEnabled = addMinute.isEnabled
    }

    private func setSymbol(_ symbol: String, title: String, shortcut: NSMenuItem, on button: NSButton) {
        shortcut.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.toolTip = "\(title) (⌘\(shortcut.keyEquivalent.uppercased()))"
        button.setAccessibilityLabel(title)
    }
}

/// A control with one square button or two segments separated by a hairline.
private class ButtonCapsule: NSStackView {
    func setButtons(_ first: TimerMenuButton, _ second: TimerMenuButton? = nil) {
        alignment = .centerY
        spacing = 1
        setHuggingPriority(.required, for: .horizontal)
        heightAnchor.constraint(equalToConstant: 26).isActive = true
        let symbols = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        for button in [first, second].compactMap({ $0 }) {
            button.title = ""
            button.imagePosition = .imageOnly
            button.isBordered = false
            button.symbolConfiguration = symbols
            addArrangedSubview(button)
            button.widthAnchor.constraint(equalTo: heightAnchor).isActive = true
            button.heightAnchor.constraint(equalTo: heightAnchor).isActive = true
        }
    }

    var outline: NSBezierPath {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: bounds.height / 2, yRadius: bounds.height / 2)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.quaternaryLabelColor.setFill()
        outline.fill()
        if arrangedSubviews.count == 2 {
            NSColor.separatorColor.setFill()
            NSRect(x: bounds.midX - spacing / 2, y: bounds.midY - 7, width: spacing, height: 14).fill()
        }
        super.draw(dirtyRect)
    }
}

private final class PauseButtonGroup: ButtonCapsule {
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
        super.draw(dirtyRect)
        guard showsMenuFocus else { return }
        let path = outline
        NSColor.keyboardFocusIndicatorColor.setStroke()
        path.lineWidth = 2
        path.stroke()
    }
}

/// A press begun on the status item reaches a button by dragging, without sending it a mouse-down.
private final class TimerMenuButton: NSButton {
    // Each segment's full square is clickable, regardless of the symbol's alignment insets.
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }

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
