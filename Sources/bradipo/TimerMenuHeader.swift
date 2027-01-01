import AppKit
import BradipoCore

/// The countdown and its controls: a minute more or less, pause or resume, and restart. During a break, the pause
/// button snoozes the break instead, as the banner's snooze button does, and its chevron lists the other lengths to
/// snooze it for in place of the pause lengths.
@MainActor
final class TimerMenuHeader: NSMenuItem, NSMenuDelegate {
    let pauseDurations = NSMenu()
    private let snoozeLengths = NSMenu()
    private let countdown = NSTextField(labelWithString: "")
    private let status = NSTextField(labelWithString: "")
    private let statusLine = NSMenuItem.sectionHeader(title: "")
    private let toggle = TimerMenuButton()
    private let chevron = TimerMenuButton()
    private let split = SplitButtonGroup()
    private let countdownControls = ButtonCapsule()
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
    /// What the snooze lengths send their action to, as the buttons do.
    private weak var actionTarget: AnyObject?
    private let togglePause: Selector
    private let snooze: Selector
    private let snoozeForLength: Selector
    /// The timer as of the last update, whose phase picks the list, and whose snooze lengths the list shows as it opens.
    private var timer: BreakTimer?
    /// Whether the keyboard has the row highlighted, which shows the focus ring while there's a list to open.
    private var highlightedByKeyboard = false
    /// The list of pause or snooze lengths while it's open. It stays the item's submenu until it closes, also if a
    /// break starts or ends meanwhile.
    private var openedList: NSMenu?
    /// Whether the list is open from the chevron, VoiceOver or the keyboard. The chevron stays highlighted until the list
    /// closes, as a menu item does while its submenu is open, also once the pointer is in the list. AppKit keeps the row
    /// highlighted meanwhile, so it's this, not the menu's highlight, that keeps the other buttons from being
    /// highlighted. The list's `menu(_:willHighlight:)` tells when the keyboard opens it.
    fileprivate private(set) var presentingChoices = false {
        didSet { if presentingChoices != oldValue { redrawCapsules() } }
    }

    /// Draws the highlight again in both capsules, which a change to the row, unlike the pointer, doesn't ask for.
    fileprivate func redrawCapsules() {
        countdownControls.needsDisplay = true
        split.needsDisplay = true
    }

    init(target: AnyObject, togglePause: Selector, snooze: Selector, snoozeForLength: Selector, restart: Selector,
         addMinute addMinuteAction: Selector, removeMinute removeMinuteAction: Selector) {
        actionTarget = target
        self.togglePause = togglePause
        self.snooze = snooze
        self.snoozeForLength = snoozeForLength
        toggleShortcut = NSMenuItem(title: "", action: togglePause, keyEquivalent: "p")
        restartShortcut = NSMenuItem(title: "", action: restart, keyEquivalent: "r")
        removeMinuteShortcut = NSMenuItem(title: "", action: removeMinuteAction, keyEquivalent: "-")
        addMinuteShortcut = NSMenuItem(title: "", action: addMinuteAction, keyEquivalent: "+")
        addMinuteUnshiftedShortcut = NSMenuItem(title: "", action: addMinuteAction, keyEquivalent: "=")
        super.init(title: "", action: nil, keyEquivalent: "")
        pauseDurations.delegate = self
        snoozeLengths.delegate = self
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

        chevron.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: nil)
        chevron.cell?.setAccessibilityRole(.menuButton)
        // The tooltip repeats the label, so, as for the status item, it mustn't be the help too. The other buttons'
        // tooltips add a shortcut, which makes them a useful hint.
        chevron.cell?.setAccessibilityHelp("")
        chevron.target = self
        chevron.action = #selector(openList(_:))
        split.setButtons(toggle, chevron)
        showList()
        // −, + and restart set the countdown: a minute less or more, or back to its full length. So they share a
        // capsule, apart from the pause button, which decides whether the countdown runs. Restart comes after +, so
        // that − and + stay right beside the countdown.
        countdownControls.setButtons(removeMinute, addMinute, reset)

        // A custom menu view can inherit the Mac's direction when only bradipo uses a right-to-left language.
        row.userInterfaceLayoutDirection = NSApp.userInterfaceLayoutDirection
        split.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        countdownControls.userInterfaceLayoutDirection = row.userInterfaceLayoutDirection
        // The room kept for another digit is on the side of the buttons.
        countdown.alignment = row.userInterfaceLayoutDirection == .rightToLeft ? .right : .left
        row.autoresizingMask = [.width]
        row.edgeInsets = NSEdgeInsets(top: 0, left: 14, bottom: 0, right: 14)
        row.alignment = .centerY
        row.spacing = 8
        row.setViews([countdown, countdownControls], in: .leading)
        row.setViews([split], in: .trailing)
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
            // On the main thread, the item is the main actor's, though AppKit doesn't mark a menu item as sendable.
            nonisolated(unsafe) let header = self
            if Thread.isMainThread, MainActor.assumeIsolated({ header.suppressesSubmenu(for: NSApp.currentEvent?.type) }) {
                return nil
            }
            return super.submenu
        }
        set { super.submenu = newValue }
    }

    func suppressesSubmenu(for eventType: NSEvent.EventType?) -> Bool {
        guard !presentingChoices, view?.window != nil else { return false }
        // AppKit checks again on mouse-up, after a button has handled the click. Only the chevron's
        // action should open the list on release.
        switch eventType {
        case .mouseMoved, .mouseEntered, .mouseExited, .leftMouseDown, .leftMouseDragged, .leftMouseUp,
             .rightMouseDown, .rightMouseDragged, .rightMouseUp:
            return true
        default: return false
        }
    }

    /// The app calls this as the menu highlights any of its items, or none.
    func willHighlight(_ highlighted: Bool) {
        highlightedByKeyboard = highlighted && NSApp.currentEvent?.type == .keyDown
        updateFocusRing()
        if !highlighted { presentingChoices = false }
        // The button under the pointer is highlighted only while the menu highlights the row or no item, so that the
        // keyboard can take the highlight to another item without leaving the button's behind.
        redrawCapsules()
    }

    // As the keyboard opens the list, AppKit highlights its first item. An app that reads the menu through
    // accessibility opens the list too, but highlights nothing, so this, unlike `menuWillOpen(_:)`, tells that the list
    // shows.
    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        if item != nil { presentingChoices = true }
    }

    /// The focus ring shows while the keyboard has the row highlighted and there's a list to open. Return doesn't
    /// reach an item with a view, so without a list there's nothing for the keyboard to do here.
    private func updateFocusRing() {
        split.showsMenuFocus = highlightedByKeyboard && super.submenu != nil
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // The snooze lengths are listed as the list opens, not with each update, which comes every second while it's
        // open: an item made again under the pointer could lose its highlight. The pause lengths never change.
        guard menu === snoozeLengths, let timer, let actionTarget else { return }
        menu.removeAllItems()
        menu.addSnoozeLengths(of: timer, action: snoozeForLength, target: actionTarget)
    }

    func menuWillOpen(_ menu: NSMenu) {
        openedList = menu
    }

    func menuDidClose(_ menu: NSMenu) {
        openedList = nil
        // A submenu opened by mouse can return keyboard focus to the header when the user presses Left.
        presentingChoices = false
        let event = NSApp.currentEvent?.type
        if self.menu?.highlightedItem === self, event == .keyDown || event == .keyUp { highlightedByKeyboard = true }
        // A break that started or ended while the list was open changes the list, and the focus ring with it. It
        // changes once AppKit is done closing this one, while the menu is still open too.
        perform(#selector(showList), with: nil, afterDelay: 0, inModes: [.eventTracking, .default])
    }

    @objc private func openList(_ sender: Any?) {
        _ = accessibilityPerformShowMenu()
    }

    override func accessibilityPerformShowMenu() -> Bool {
        nonisolated(unsafe) let header = self
        // An app that kept the row's element can ask once the menu has closed, which would leave the chevron
        // highlighted at the next opening.
        guard Thread.isMainThread, super.submenu != nil, MainActor.assumeIsolated({ header.view?.window != nil }) else {
            return false
        }
        MainActor.assumeIsolated { header.presentingChoices = true }
        // AppKit selects the first choice in the same tracking session. It returns false for this
        // custom-view item even when it opens the submenu.
        _ = super.accessibilityPerformPress()
        return true
    }

    override func accessibilityPerformPress() -> Bool {
        accessibilityPerformShowMenu()
    }

    // During a break without another length to snooze it for, there's no list to show. The snooze button is among
    // the row's controls then.
    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        if selector == #selector(accessibilityPerformShowMenu) || selector == #selector(accessibilityPerformPress) {
            return super.submenu != nil
        }
        return super.isAccessibilitySelectorAllowed(selector)
    }

    // For an item with a submenu, AppKit lists only the submenu, so VoiceOver and Voice Control can't find the buttons
    // beside the countdown. List the row's controls after the submenu, as AppKit does for a custom view without one,
    // such as the status line's, and as it does for this row while there's no list.
    override func accessibilityChildren() -> [Any]? {
        let submenu = super.accessibilityChildren() ?? []
        guard Thread.isMainThread, super.submenu != nil else { return submenu }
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

    /// With `dimmed`, the countdown is dimmed, as the menu bar's is behind its state symbol.
    func update(timer: BreakTimer, text: StatusText, dimmed: Bool) {
        // On macOS 15, a menu has a vibrant appearance. Painted in its grays, the capsules' hairlines and highlight
        // come out the same gray as the capsule, so the row takes the app's own appearance, which newer menus have.
        if #unavailable(macOS 26) { row.appearance = NSApp.effectiveAppearance }
        countdown.stringValue = timer.formattedRemainingTime
        // The tertiary color is about as dim as the menu bar's digits, and follows the menu's appearance.
        countdown.textColor = dimmed ? .tertiaryLabelColor : .labelColor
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
        self.timer = timer
        let resting = timer.phase == .resting
        // During a break the button, and ⌘P with it, snoozes the break for the snooze length set, as the banner's
        // snooze button does: a pause button would be a second way to end the break, beside Stop below it. Its tooltip
        // says how long the snooze lasts, and VoiceOver and Voice Control know it by the action's name, Snooze Short
        // Break or Snooze Long Break.
        if resting {
            setSymbol("zzz", title: text.snoozeActionTitle, help: text.snoozeActionHelp, shortcut: toggleShortcut,
                      on: toggle)
        } else {
            let paused = timer.isManuallyPaused
            setSymbol(paused ? "play.fill" : "pause.fill",
                      title: String(bradipo: paused ? "Resume Reminders" : "Pause Reminders"), shortcut: toggleShortcut,
                      on: toggle)
        }
        toggle.action = resting ? snooze : togglePause
        toggleShortcut.action = toggle.action
        // A strict break can't be snoozed.
        toggle.isEnabled = !resting || timer.canSnooze
        toggleShortcut.isEnabled = toggle.isEnabled
        showList()
        removeMinute.isEnabled = timer.canMoveCountdown(by: -BreakTimer.countdownStep)
        addMinute.isEnabled = timer.canMoveCountdown(by: BreakTimer.countdownStep)
        removeMinuteShortcut.isEnabled = removeMinute.isEnabled
        addMinuteShortcut.isEnabled = addMinute.isEnabled
        addMinuteUnshiftedShortcut.isEnabled = addMinute.isEnabled
    }

    /// The tooltip says `help`, or else `title`, with the shortcut. Setting the same again changes nothing, which an
    /// update every second would otherwise redraw.
    private func setSymbol(_ symbol: String, title: String, help: String? = nil, shortcut: NSMenuItem,
                           on button: NSButton) {
        let toolTip = "\(help ?? title) (⌘\(shortcut.keyEquivalent.uppercased()))"
        guard shortcut.title != title || button.toolTip != toolTip else { return }
        shortcut.title = title
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        button.toolTip = toolTip
        // As for a label, a button's accessibility element is its cell, which otherwise goes by the symbol's own
        // description, such as "Utility Alarms (Snooze)".
        button.cell?.setAccessibilityLabel(title)
    }

    /// Makes the list for the timer the one the chevron and the item's submenu open: the pause lengths, or during a
    /// break the other lengths to snooze it for, as the banner's arrow lists. A list that's open stays until it closes:
    /// a pause chosen from it during a break snoozes the break first, and a snooze length chosen once the break is over
    /// beeps.
    ///
    /// A break can have no other length to snooze it for, such as outside working hours or during a strict break. The
    /// chevron is hidden then.
    /// The item's title names the list, as its help for VoiceOver, which reads the countdown as the item's title
    /// instead (see `StatusText.menuAccessibilityLabel`).
    @objc private func showList() {
        // Also when the list stays, as the keyboard can have come back to the row from it.
        defer { updateFocusRing() }
        let list = timer?.phase != .resting ? pauseDurations : timer?.hasSnoozeChoice == true ? snoozeLengths : nil
        guard openedList == nil, super.submenu !== list else { return }
        submenu = list
        let name = list === pauseDurations ? String(bradipo: "Pause duration")
            : list === snoozeLengths ? String(bradipo: "Snooze for another length") : ""
        title = name
        setAccessibilityHelp(name)
        chevron.toolTip = name
        chevron.cell?.setAccessibilityLabel(name)
        chevron.isHidden = list == nil
        // The hairline between the two buttons goes with the chevron.
        split.needsDisplay = true
    }
}

/// A control with one round button, or with segments separated by hairlines. The button under the pointer is
/// highlighted, as a menu item is: at once, and without the accent color, which in Control Center means a button is on.
private class ButtonCapsule: NSStackView {
    func setButtons(_ buttons: TimerMenuButton...) {
        alignment = .centerY
        spacing = 1
        // The outline is drawn a point inside the ends, which leaves room for the focus ring. The buttons start and end
        // there too, so that each symbol is centered in the part of its segment that shows.
        edgeInsets = NSEdgeInsets(top: 0, left: 1, bottom: 0, right: 1)
        setHuggingPriority(.required, for: .horizontal)
        heightAnchor.constraint(equalToConstant: 26).isActive = true
        let symbols = NSImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        for button in buttons {
            button.title = ""
            button.imagePosition = .imageOnly
            button.isBordered = false
            button.symbolConfiguration = symbols
            addArrangedSubview(button)
            // Two points narrower than the capsule is tall, so that with the insets a capsule with one button is
            // a circle.
            button.widthAnchor.constraint(equalTo: heightAnchor, constant: -2).isActive = true
            button.heightAnchor.constraint(equalTo: heightAnchor).isActive = true
            // The capsule draws the highlight, as a button can't round it at the capsule's ends. The areas track the
            // pointer while another app is active, as one usually is while the menu is open, and during a drag from
            // the status item.
            button.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways,
                                                                         .inVisibleRect, .enabledDuringMouseDrag],
                                                  owner: self))
        }
    }

    var outline: NSBezierPath {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: bounds.height / 2, yRadius: bounds.height / 2)
    }

    /// The button a click is pressing, or else the one under the pointer while the menu highlights the row or no item.
    /// While the list is open, there's none, as the chevron is the row's only highlight. A disabled button isn't
    /// highlighted, also if it's disabled during the press. The capsule redraws as the pointer enters or leaves a button,
    /// and as the menu's highlight or the list changes.
    var highlightedButton: TimerMenuButton? {
        let header = enclosingMenuItem as? TimerMenuHeader
        guard header?.presentingChoices != true else { return nil }
        let buttons = arrangedSubviews.compactMap { $0 as? TimerMenuButton }.filter { !$0.isHidden && $0.isEnabled }
        if let pressed = buttons.first(where: \.isHighlighted) { return pressed }
        // A click stays with its button until the release, which clicks nothing elsewhere, so while the pointer is
        // dragged off the button, no button in the row is highlighted. AppKit doesn't highlight the row while it has no
        // list, as it has no action of its own, but its buttons still take a click. Another item highlighted means the
        // keyboard has taken the highlight away.
        guard !TimerMenuButton.tracksClick, let window, let header,
              header.menu?.highlightedItem.map({ $0 === header }) ?? true else { return nil }
        let pointer = convert(window.mouseLocationOutsideOfEventStream, from: nil)
        return buttons.first { $0.frame.contains(pointer) }
    }

    override func mouseEntered(with event: NSEvent) { needsDisplay = true }
    override func mouseExited(with event: NSEvent) { needsDisplay = true }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.quaternaryLabelColor.setFill()
        outline.fill()
        // The highlight is another layer of the capsule's gray, or two while the button is pressed. It fills the
        // segment out to the hairlines and to the capsule's round ends.
        let highlighted = highlightedButton
        if let highlighted {
            NSGraphicsContext.saveGraphicsState()
            outline.addClip()
            let segment = NSRect(x: highlighted.frame.minX, y: bounds.minY, width: highlighted.frame.width,
                                 height: bounds.height)
            for _ in 0 ..< (highlighted.isHighlighted ? 2 : 1) { segment.fill(using: .sourceOver) }
            NSGraphicsContext.restoreGraphicsState()
        }
        // A hairline fills the gap left of each segment that shows, except the leftmost, and except beside the
        // highlighted segment, as in a segmented control. The segments go by where they are, as a right-to-left layout
        // puts the first button on the right.
        NSColor.separatorColor.setFill()
        let starts = arrangedSubviews.filter { !$0.isHidden }.map(\.frame.minX).sorted()
        for start in starts.dropFirst() {
            let hairline = NSRect(x: start - spacing, y: bounds.midY - 7, width: spacing, height: 14)
            if let highlighted, hairline.intersects(highlighted.frame.insetBy(dx: -spacing, dy: 0)) { continue }
            hairline.fill()
        }
        super.draw(dirtyRect)
    }
}

/// The pause or snooze button and its chevron.
private final class SplitButtonGroup: ButtonCapsule {
    // While the list is open, the chevron is highlighted. It comes after the pause button.
    override var highlightedButton: TimerMenuButton? {
        (enclosingMenuItem as? TimerMenuHeader)?.presentingChoices == true ? arrangedSubviews.last as? TimerMenuButton
            : super.highlightedButton
    }

    var showsMenuFocus = false {
        didSet { if showsMenuFocus != oldValue { needsDisplay = true } }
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

/// A segment of a capsule, whose highlight the capsule draws. A press begun on the status item reaches a button by
/// dragging, without sending it a mouse-down.
private final class TimerMenuButton: NSButton {
    override class var cellClass: AnyClass? {
        get { TimerMenuButtonCell.self }
        set {}
    }

    // A button disabled under the pointer, such as + at its limit, loses its highlight.
    override var isEnabled: Bool {
        didSet { if isEnabled != oldValue { superview?.needsDisplay = true } }
    }

    // On macOS 15, a button that changes while the menu is closed, such as from pause to play, would show as gray as a
    // disabled one the next time the menu opens. Setting it again in the window gives it its color back.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if #available(macOS 26, *) { return }
        guard window != nil else { return }
        let enabled = isEnabled
        isEnabled = enabled
    }

    // Each segment is clickable to its edges, regardless of the symbol's alignment insets.
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }

    /// Whether a click is tracking one of the row's buttons, from its mouse-down to its release, which NSButton waits
    /// for inside `mouseDown(with:)`. With one pointer, there's one such button at most. The tracking areas' events wait
    /// until the release too.
    private(set) static var tracksClick = false

    override func mouseDown(with event: NSEvent) {
        Self.tracksClick = true
        defer {
            Self.tracksClick = false
            // The button under the pointer is highlighted again, also in the other capsule.
            (enclosingMenuItem as? TimerMenuHeader)?.redrawCapsules()
        }
        super.mouseDown(with: event)
    }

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

/// The capsule shows a button's cell highlight, which AppKit turns on as a click presses the button, off as the pointer
/// leaves it during the press, and on again as the pointer returns. AppKit doesn't go through `isHighlighted` for it.
private final class TimerMenuButtonCell: NSButtonCell {
    override func highlight(_ flag: Bool, withFrame cellFrame: NSRect, in controlView: NSView) {
        super.highlight(flag, withFrame: cellFrame, in: controlView)
        controlView.superview?.needsDisplay = true
    }
}
