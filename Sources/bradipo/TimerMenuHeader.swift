import AppKit
import BradipoCore

/// The countdown and its controls: a minute more or less, pause or resume, and restart, and in the minute before a
/// break, a button that snoozes it.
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
    private let snooze = TimerMenuButton()
    private let row = NSStackView(frame: NSRect(x: 0, y: 0, width: 250, height: 46))
    private let toggleShortcut: NSMenuItem
    private let restartShortcut: NSMenuItem
    private let removeMinuteShortcut: NSMenuItem
    private let addMinuteShortcut: NSMenuItem
    /// ⌘= for ⌘+, which takes Shift on many layouts, as Safari's Zoom In has.
    private let addMinuteUnshiftedShortcut: NSMenuItem
    private let snoozeShortcut: NSMenuItem
    /// While tracking a popup, AppKit matches shortcuts on its menu items, which are hidden. The buttons show theirs
    /// in tooltips.
    private var shortcuts: [NSMenuItem] {
        [toggleShortcut, restartShortcut, removeMinuteShortcut, addMinuteShortcut, addMinuteUnshiftedShortcut,
         snoozeShortcut]
    }
    /// What VoiceOver calls the row's action that snoozes the break, while it offers one.
    private var snoozeActionName: String?

    init(target: AnyObject, togglePause: Selector, restart: Selector, addMinute addMinuteAction: Selector,
         removeMinute removeMinuteAction: Selector, snooze snoozeBreak: Selector) {
        toggleShortcut = NSMenuItem(title: "", action: togglePause, keyEquivalent: "p")
        restartShortcut = NSMenuItem(title: "", action: restart, keyEquivalent: "r")
        removeMinuteShortcut = NSMenuItem(title: "", action: removeMinuteAction, keyEquivalent: "-")
        addMinuteShortcut = NSMenuItem(title: "", action: addMinuteAction, keyEquivalent: "+")
        addMinuteUnshiftedShortcut = NSMenuItem(title: "", action: addMinuteAction, keyEquivalent: "=")
        snoozeShortcut = NSMenuItem(title: "", action: snoozeBreak, keyEquivalent: "s")
        let menuTitle = String(bradipo: "Pause duration")
        super.init(title: menuTitle, action: nil, keyEquivalent: "")
        submenu = pauseDurations
        pauseDurations.delegate = self
        countdown.font = .monospacedDigitSystemFont(ofSize: 26, weight: .semibold)
        countdown.textColor = .labelColor
        // Adding minutes can take a countdown under 10:00 past it, which takes another digit. Keeping room for one
        // keeps the buttons beside the countdown in place, so that clicking + again doesn't land on −.
        let widest = NSTextField(labelWithString: "00:00")
        widest.font = countdown.font
        countdown.widthAnchor.constraint(greaterThanOrEqualToConstant: widest.intrinsicContentSize.width).isActive = true

        let reset = TimerMenuButton()
        reset.bezelStyle = .circular
        snooze.bezelStyle = .circular
        snooze.isHidden = true
        for shortcut in shortcuts {
            shortcut.target = target
            shortcut.isHidden = true
            shortcut.allowsKeyEquivalentWhenHidden = true
        }
        for (button, shortcut) in [(toggle, toggleShortcut), (reset, restartShortcut),
                                   (removeMinute, removeMinuteShortcut), (addMinute, addMinuteShortcut),
                                   (snooze, snoozeShortcut)] {
            button.title = ""
            button.imagePosition = .imageOnly
            button.target = target
            button.action = shortcut.action
        }
        setSymbol("arrow.counterclockwise", title: String(bradipo: "Restart Timer"), shortcut: restartShortcut, on: reset)
        setSymbol("minus", title: String(bradipo: "Remove a minute"), shortcut: removeMinuteShortcut, on: removeMinute)
        setSymbol("plus", title: String(bradipo: "Add a minute"), shortcut: addMinuteShortcut, on: addMinute)

        durations.title = ""
        durations.imagePosition = .imageOnly
        durations.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
        durations.symbolConfiguration = .init(pointSize: 10, weight: .semibold)
        durations.toolTip = menuTitle
        durations.setAccessibilityRole(.menuButton)
        durations.setAccessibilityLabel(menuTitle)
        durations.target = self
        durations.action = #selector(openDurations)
        for button in [toggle, durations, removeMinute, addMinute] { button.isBordered = false }
        split.setHalves(toggle, width: 28, durations, width: 22)

        // Beside the countdown, as the two halves of one control like the pause button and its arrow.
        let minutes = ButtonCapsule()
        for button in [removeMinute, addMinute] { button.symbolConfiguration = .init(pointSize: 11, weight: .semibold) }
        minutes.setHalves(removeMinute, width: 25, addMinute, width: 25)

        // A custom menu view can inherit the Mac's direction when only bradipo uses a right-to-left language.
        row.userInterfaceLayoutDirection = NSApp.userInterfaceLayoutDirection
        split.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        minutes.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        // The room kept for another digit is on the side of the buttons.
        countdown.alignment = row.userInterfaceLayoutDirection == .rightToLeft ? .right : .left
        row.autoresizingMask = [.width]
        row.edgeInsets = NSEdgeInsets(top: 4, left: 14, bottom: 2, right: 12)
        row.spacing = 8
        row.setViews([countdown, minutes], in: .leading)
        // The trailing views keep to the trailing edge, so the snooze button comes in beside the others without moving
        // them.
        row.setViews([snooze, split, reset], in: .trailing)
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
        removeMinute.isEnabled = timer.canMoveCountdown(by: -BreakTimer.countdownStep)
        addMinute.isEnabled = timer.canMoveCountdown(by: BreakTimer.countdownStep)
        removeMinuteShortcut.isEnabled = removeMinute.isEnabled
        addMinuteShortcut.isEnabled = addMinute.isEnabled
        addMinuteUnshiftedShortcut.isEnabled = addMinute.isEnabled
        updateSnooze(timer: timer, text: text)
    }

    /// In the minute before a break, the row offers to snooze it for the snooze length, as `BreakTimer.canSnooze`
    /// allows. During a break, the menu's own snooze action does.
    private func updateSnooze(timer: BreakTimer, text: StatusText) {
        let canSnooze = timer.phase == .working && timer.canSnooze
        if snooze.isHidden == canSnooze { snooze.isHidden = !canSnooze }
        snoozeShortcut.isEnabled = canSnooze
        if snoozeShortcut.title != text.snoozeActionTitle || snooze.accessibilityHelp() != text.snoozeActionSubtitle {
            setSymbol("zzz", title: text.snoozeActionTitle, detail: text.snoozeActionSubtitle, shortcut: snoozeShortcut,
                      on: snooze)
        }
        // VoiceOver reaches the row as one menu item, which opens the pause's durations, and not the buttons in it. So
        // the item offers the snooze among its actions, with when the break starts after it.
        let actionName = canSnooze ? "\(text.snoozeActionTitle), \(text.snoozeActionSubtitle)" : nil
        if snoozeActionName != actionName {
            snoozeActionName = actionName
            setAccessibilityCustomActions(actionName.map { name in
                [NSAccessibilityCustomAction(name: name) { [weak self] in
                    guard let self, !snooze.isHidden else { return false }
                    snooze.performClick(nil)
                    return true
                }]
            })
        }
        // The row keeps room for the snooze button while it's hidden, so the menu doesn't widen as it comes in.
        let hiddenWidth = snooze.isHidden ? snooze.intrinsicContentSize.width + row.spacing : 0
        let width = ceil(row.fittingSize.width + hiddenWidth)
        if row.frame.width < width { row.setFrameSize(NSSize(width: width, height: row.frame.height)) }
    }

    /// `detail` goes under the title in the tooltip, as a menu item's subtitle does, and VoiceOver reads it as help.
    private func setSymbol(_ symbol: String, title: String, detail: String? = nil, shortcut: NSMenuItem,
                           on button: NSButton) {
        shortcut.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        let toolTip = "\(title) (⌘\(shortcut.keyEquivalent.uppercased()))"
        button.toolTip = detail.map { "\(toolTip)\n\($0)" } ?? toolTip
        button.setAccessibilityLabel(title)
        button.setAccessibilityHelp(detail)
    }
}

/// Buttons that are the halves of one control, on the capsule they share.
private class ButtonCapsule: NSStackView {
    /// Puts `first` and `second` side by side, as wide as given, with a hairline between them.
    func setHalves(_ first: NSView, width firstWidth: CGFloat, _ second: NSView, width secondWidth: CGFloat) {
        let divider = NSBox()
        divider.boxType = .separator
        divider.setAccessibilityElement(false)
        spacing = 0
        setViews([first, divider, second], in: .leading)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: firstWidth + 1 + secondWidth),
            heightAnchor.constraint(equalToConstant: 24),
            first.widthAnchor.constraint(equalToConstant: firstWidth),
            second.widthAnchor.constraint(equalToConstant: secondWidth),
            first.heightAnchor.constraint(equalTo: heightAnchor),
            second.heightAnchor.constraint(equalTo: heightAnchor),
            divider.widthAnchor.constraint(equalToConstant: 1),
            divider.heightAnchor.constraint(equalToConstant: 14),
        ])
    }

    var outline: NSBezierPath {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: bounds.height / 2, yRadius: bounds.height / 2)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.quaternaryLabelColor.setFill()
        outline.fill()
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
