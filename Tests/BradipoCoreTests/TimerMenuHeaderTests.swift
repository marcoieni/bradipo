import AppKit
import BradipoCore
import Testing
@testable import bradipo

/// What the countdown row's buttons, shortcuts and lists send, which the tests tell apart by their selectors.
@MainActor private final class MenuActions: NSObject {
    @objc func togglePause() {}
    @objc func snooze() {}
    @objc func snoozeForLength(_ sender: NSMenuItem) {}
    @objc func restart() {}
    @objc func addMinute() {}
    @objc func removeMinute() {}
}

/// The row holds its target weakly, as a menu item does, so it lives as long as the tests.
@MainActor private let actions = MenuActions()

/// A countdown row whose buttons and lists send to `actions`, as the status menu's sends to the app.
@MainActor private func header() -> TimerMenuHeader {
    // The row reads the app's layout direction as it's made.
    _ = NSApplication.shared
    return TimerMenuHeader(target: actions, togglePause: #selector(MenuActions.togglePause),
                           snooze: #selector(MenuActions.snooze),
                           snoozeForLength: #selector(MenuActions.snoozeForLength(_:)),
                           restart: #selector(MenuActions.restart), addMinute: #selector(MenuActions.addMinute),
                           removeMinute: #selector(MenuActions.removeMinute))
}

/// Shows `timer` in the row, as each tick does while the menu is open, with the countdown `dimmed` or not.
@MainActor private func show(_ timer: BreakTimer, in header: TimerMenuHeader, dimmed: Bool = false) {
    header.update(timer: timer, text: StatusText(for: timer, meetingCause: nil, nextWorkingHoursBoundary: nil,
                                                 at: moment("2026-11-30T14:00:00+01:00"), in: rome),
                  dimmed: dimmed)
}

/// The items of `list` that snooze the break, filled in as AppKit has the list's delegate do as it opens.
@MainActor private func snoozeLengths(in list: NSMenu) -> [NSMenuItem] {
    list.delegate?.menuNeedsUpdate?(list)
    return list.items.filter { $0.action == #selector(MenuActions.snoozeForLength(_:)) }
}

/// The row's button that VoiceOver and Voice Control know by `name`, found through its cell, which the row lists.
@MainActor private func button(named name: String, in header: TimerMenuHeader) -> NSButton? {
    let cells = (header.accessibilityChildren() ?? []).compactMap { $0 as? NSButtonCell }
    return cells.first { $0.accessibilityLabel() == name }?.controlView as? NSButton
}

/// Runs the run loop as AppKit runs it while the status menu is open, until `done` or for a second at most, for what
/// the row does once AppKit is done with a list.
@MainActor private func runMenuTracking(until done: () -> Bool) {
    let deadline = Date(timeIntervalSinceNow: 1)
    while !done(), Date() < deadline {
        // A list closes back into the status menu, which is still open, so only what runs while a menu tracks the
        // pointer and keys gets to run here.
        RunLoop.current.run(mode: .eventTracking, before: Date(timeIntervalSinceNow: 0.01))
    }
}

/// How opaque `capsule`'s own drawing is along its middle, from left to right, a column for each point: at 1x, in the
/// light appearance, without the buttons on it.
@MainActor private func opacities(of capsule: NSView) throws -> [CGFloat] {
    let width = Int(capsule.bounds.width), height = Int(capsule.bounds.height)
    let bitmap = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    // Whatever the appearance the tests run in. A vibrant one would draw the outline opaque, with no hairline to find.
    let aqua = try #require(NSAppearance(named: .aqua))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    aqua.performAsCurrentDrawingAppearance { capsule.draw(capsule.bounds) }
    NSGraphicsContext.restoreGraphicsState()
    return (0..<width).map { bitmap.colorAt(x: $0, y: height / 2)?.alphaComponent ?? 0 }
}

/// The parts of `capsule` that show, in its own coordinates, from left to right: its outline, split at the hairlines
/// between its segments. They're read off its own drawing, as `opacities(of:)` reads it.
@MainActor private func visibleSegments(of capsule: NSView) throws -> [Range<CGFloat>] {
    let alphas = try opacities(of: capsule)
    let width = alphas.count
    // A quarter of the way along is away from the ends and the hairlines, also with three segments. In the light
    // appearance, both the outline and a hairline are translucent, so a hairline, drawn over the outline, is more
    // opaque than that.
    let outline = alphas[width / 4]
    var segments: [Range<CGFloat>] = []
    var start: Int?
    for (x, alpha) in (alphas + [0]).enumerated() {
        // An antialiased column at an end counts if it's mostly covered.
        let shows = alpha > outline / 2 && alpha <= outline
        if shows, start == nil { start = x }
        if !shows, let first = start {
            segments.append(CGFloat(first)..<CGFloat(x))
            start = nil
        }
    }
    return segments
}

/// The 20-minute work interval that bradipo starts with, with a 5-minute snooze.
private var working: BreakTimer { BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 5 * 60, now: 0) }

/// A short break after that interval, which leaves several lengths to snooze it for.
private var resting: BreakTimer {
    var timer = working
    timer.startBreak(at: 0, activity: .active)
    return timer
}

@MainActor @Test func duringABreakTheRowsListHasTheOtherLengthsToSnoozeFor() throws {
    let header = header()
    show(resting, in: header)
    let list = try #require(header.submenu)
    let lengths = snoozeLengths(in: list)
    // The presets that fit in the 20-minute work interval, in seconds, without the 5 minutes set, which the snooze
    // button beside the chevron snoozes for.
    #expect(lengths.map(\.tag) == [20, 60, 120, 600])
    // A length chosen from the list is for this snooze alone and leaves the one set as it is, so a check, which in a
    // menu marks a choice that moves to the item picked next, would mislead.
    #expect(lengths.allSatisfy { $0.state == .off })
    // Under its heading, the list holds those lengths alone. `snoozeLengths(in:)` keeps only the items that snooze,
    // so it would miss another, such as an item for the 5 minutes set that snoozes nothing and is there to be checked.
    #expect(list.items.first?.isSectionHeader == true)
    #expect(Array(list.items.dropFirst()) == lengths)
    // VoiceOver's press on the row opens that list.
    #expect(header.isAccessibilitySelectorAllowed(#selector(NSMenuItem.accessibilityPerformPress)))
}

@MainActor @Test func aBreakWithNoOtherLengthToSnoozeForLeavesTheRowWithoutAList() {
    var timer = resting
    // Working hours end during the break, so a snooze would have it wait for them, however long that is.
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    #expect(!timer.hasSnoozeChoice)

    let header = header()
    show(timer, in: header)
    #expect(header.submenu == nil)
    // With nothing to open, VoiceOver isn't offered a press on the row, which would do nothing. It finds the snooze
    // button among the row's controls instead, and no chevron beside it.
    #expect(!header.isAccessibilitySelectorAllowed(#selector(NSMenuItem.accessibilityPerformPress)))
    let buttons = (header.accessibilityChildren() ?? []).compactMap { $0 as? NSButtonCell }
    #expect(buttons.map { $0.accessibilityLabel() } == [
        "Remove a minute", "Add a minute", "Restart Timer", "Snooze Short Break",
    ])
}

@MainActor @Test func voiceOverAndVoiceControlKnowTheRowsButtonsByWhatTheyDo() throws {
    let header = header()
    show(resting, in: header)
    // The row lists its buttons' cells, which VoiceOver reads and Voice Control clicks by name. A cell goes by its
    // symbol's own description unless it's named, such as "Utility Alarms (Snooze)" for the snooze button. They're in
    // the row's order, with restart after − and +, as all three set the countdown.
    let buttons = (header.accessibilityChildren() ?? []).compactMap { $0 as? NSButtonCell }
    #expect(buttons.map { $0.accessibilityLabel() } == [
        "Remove a minute", "Add a minute", "Restart Timer", "Snooze Short Break", "Snooze for another length",
    ])
    // The chevron opens a list.
    let chevron = try #require(buttons.first { $0.accessibilityLabel() == "Snooze for another length" })
    #expect(chevron.accessibilityRole() == .menuButton)
    // A cell's help is otherwise its button's tooltip, which for the chevron only repeats its name.
    #expect(chevron.accessibilityHelp() == "")
}

@MainActor @Test func theButtonBesideTheCountdownPausesBetweenBreaksAndSnoozesDuringOne() throws {
    let header = header()
    show(working, in: header)
    let pause = try #require(button(named: "Pause Reminders", in: header))
    #expect(pause.action == #selector(MenuActions.togglePause))
    #expect(pause.target === actions)

    // During a break, the button snoozes it instead. A pause would snooze it too, but would then keep reminders paused
    // with no end.
    show(resting, in: header)
    let snooze = try #require(button(named: "Snooze Short Break", in: header))
    #expect(snooze.action == #selector(MenuActions.snooze))
    #expect(snooze.target === actions)
}

@MainActor @Test func commandPPausesBetweenBreaksAndSnoozesDuringOne() throws {
    let header = header()
    let menu = NSMenu()
    header.add(to: menu)
    // AppKit matches shortcuts on the menu's items while it's open, so ⌘P is a hidden item beside the row.
    let commandP = try #require(menu.items.first { $0.keyEquivalent == "p" && $0.isHidden })

    show(working, in: header)
    #expect(commandP.action == #selector(MenuActions.togglePause))
    show(resting, in: header)
    #expect(commandP.action == #selector(MenuActions.snooze))
}

@MainActor @Test func duringAStrictBreakTheRowOnlyMakesItLonger() throws {
    let header = header()
    let menu = NSMenu()
    // As the status menu, so that its items say whether they work rather than whether their target responds.
    menu.autoenablesItems = false
    header.add(to: menu)
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 5 * 60, now: 0)
    timer.strictBreaks = true
    timer.startBreak(at: 0, activity: .active)
    show(timer, in: header)

    #expect(try #require(button(named: "Snooze Short Break", in: header)).isEnabled == false)
    #expect(try #require(button(named: "Remove a minute", in: header)).isEnabled == false)
    #expect(try #require(button(named: "Add a minute", in: header)).isEnabled)
    #expect(try #require(button(named: "Restart Timer", in: header)).isEnabled)
    // Nor is there a list of other lengths to snooze it for, or a chevron to open one.
    #expect(header.submenu == nil)
    #expect(button(named: "Snooze for another length", in: header) == nil)
    // The shortcuts go by the buttons.
    func shortcutWorks(_ key: String) -> Bool? { menu.items.first { $0.keyEquivalent == key }?.isEnabled }
    #expect(shortcutWorks("p") == false)
    #expect(shortcutWorks("-") == false)
    #expect(shortcutWorks("+") == true)
    #expect(shortcutWorks("r") == true)

    // A minute that was added can be taken back.
    timer.moveCountdown(by: 60, at: 0)
    show(timer, in: header)
    #expect(try #require(button(named: "Remove a minute", in: header)).isEnabled)
    #expect(shortcutWorks("-") == true)
    timer.moveCountdown(by: -60, at: 0)
    show(timer, in: header)
    #expect(try #require(button(named: "Remove a minute", in: header)).isEnabled == false)

    // Once the break is over, reminders can be paused again.
    timer.tick(at: 5 * 60, activity: .active)
    show(timer, in: header)
    #expect(try #require(button(named: "Pause Reminders", in: header)).isEnabled)
    #expect(shortcutWorks("p") == true)
    #expect(header.submenu === header.pauseDurations)
}

@MainActor @Test func mouseUpExposesPauseDurationsOnlyWhenTheChevronOpensThem() throws {
    let header = header()
    show(working, in: header)
    let row = try #require(header.view)
    let chevron = try #require(button(named: "Pause duration", in: header))
    let window = NSWindow(contentRect: row.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = row

    // AppKit asks the item for its submenu again after the button has tracked the click through its release.
    #expect(header.suppressesSubmenu(for: .leftMouseUp))
    #expect(header.suppressesSubmenu(for: .rightMouseUp))
    #expect(!header.suppressesSubmenu(for: .keyDown))

    chevron.performClick(nil)
    #expect(!header.suppressesSubmenu(for: .leftMouseUp))
    #expect(header.submenu === header.pauseDurations)
}

@MainActor @Test func aPauseListLeftOpenAsABreakStartsGivesWayToTheSnoozeListOnceItCloses() throws {
    let header = header()
    show(working, in: header)
    header.menuWillOpen(header.pauseDurations)

    // A list stays while it's open, so its items don't change under the pointer.
    show(resting, in: header)
    #expect(header.submenu === header.pauseDurations)

    // AppKit tells the row the list closed while it's still closing it, so the list stays the row's for now.
    header.menuDidClose(header.pauseDurations)
    #expect(header.submenu === header.pauseDurations)
    // Once AppKit is done, on a later pass of the run loop while the status menu is still open, the row swaps the list
    // for the break's, without waiting for the next update.
    runMenuTracking { header.submenu !== header.pauseDurations }
    #expect(!snoozeLengths(in: try #require(header.submenu)).isEmpty)
}

@MainActor @Test func aSnoozeListLeftOpenAsALinkPausesRemindersGivesWayToThePauseListOnceItCloses() throws {
    let header = header()
    show(resting, in: header)
    let snoozeList = try #require(header.submenu)
    // The snooze list, which is to give way once it closes.
    #expect(!snoozeLengths(in: snoozeList).isEmpty)
    header.menuWillOpen(snoozeList)

    // A link that pauses during the break snoozes it, then pauses reminders. The list stays while it's open.
    var timer = resting
    timer.pause(until: nil, at: 1)
    show(timer, in: header)
    #expect(header.submenu === snoozeList)

    // AppKit tells the row the list closed while it's still closing it, so the list stays the row's for now.
    header.menuDidClose(snoozeList)
    #expect(header.submenu === snoozeList)
    // Then the row swaps it on its own: a pause with no end brings no tick, and so no update, so the snooze list
    // would otherwise stay for as long as the menu is open, with lengths that only beep.
    runMenuTracking { header.submenu !== snoozeList }
    #expect(header.submenu === header.pauseDurations)
}

@MainActor @Test func eachButtonInTheRowSpansWhatShowsOfItsSegment() throws {
    let header = header()
    show(working, in: header)
    try #require(header.view).layoutSubtreeIfNeeded()
    let minus = try #require(button(named: "Remove a minute", in: header))
    let plus = try #require(button(named: "Add a minute", in: header))
    let restart = try #require(button(named: "Restart Timer", in: header))
    // Restart shares the capsule of − and +, so the capsule shows three segments, with a hairline between each two.
    let minutes = try visibleSegments(of: #require(minus.superview))
    // The outline is drawn a point inside the capsule's ends. A button that went on to the end would center its symbol
    // half a point toward it, which pushes − and restart away from +. The segments go from left to right, and − is on
    // the right in a right-to-left layout, so the buttons are put in that order too.
    let thirds = [minus, plus, restart].map { $0.frame.minX..<$0.frame.maxX }.sorted { $0.lowerBound < $1.lowerBound }
    #expect(minutes == thirds)
    // The same goes for the pause button and its chevron, whose capsule draws its own focus ring on that outline.
    let pause = try #require(button(named: "Pause Reminders", in: header))
    let chevron = try #require(button(named: "Pause duration", in: header))
    let split = try visibleSegments(of: #require(pause.superview))
    let halves = [pause, chevron].map { $0.frame.minX..<$0.frame.maxX }.sorted { $0.lowerBound < $1.lowerBound }
    #expect(split == halves)
}

@MainActor @Test func aCapsuleWithASingleButtonIsACircleAroundIt() throws {
    var timer = resting
    // Without another length to snooze the break for, the chevron is hidden, which leaves the snooze button alone on
    // its capsule.
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    let header = header()
    show(timer, in: header)
    try #require(header.view).layoutSubtreeIfNeeded()
    let snooze = try #require(button(named: "Snooze Short Break", in: header))
    let capsule = try #require(snooze.superview)
    #expect(capsule.bounds.width == capsule.bounds.height)
    // With no hairline, the capsule shows in one piece, which the button spans.
    let circle = try visibleSegments(of: capsule)
    #expect(circle == [snooze.frame.minX..<snooze.frame.maxX])
    // The outline is drawn a point inside the capsule's ends, so nothing shows at either end. AppKit leaves the hidden
    // chevron at the left end, where a hairline drawn for it would show.
    let middle = try opacities(of: capsule)
    #expect(middle.first == 0)
    #expect(middle.last == 0)
}

@MainActor @Test func aDimmedCountdownGoesBackToTheMenusTextColor() throws {
    let header = header()
    let countdown = try #require((header.view as? NSStackView)?.views(in: .leading).first as? NSTextField)
    show(working, in: header, dimmed: true)
    #expect(countdown.textColor == .tertiaryLabelColor)
    show(working, in: header, dimmed: false)
    #expect(countdown.textColor == .labelColor)
}

@MainActor @Test func aPressedButtonFillsItsSegmentInPlaceOfTheHairlinesBesideIt() throws {
    let header = header()
    show(working, in: header)
    try #require(header.view).layoutSubtreeIfNeeded()
    let minus = try #require(button(named: "Remove a minute", in: header))
    let plus = try #require(button(named: "Add a minute", in: header))
    let restart = try #require(button(named: "Restart Timer", in: header))
    let capsule = try #require(plus.superview)
    // As AppKit does as a click presses the button.
    plus.highlight(true)
    let alphas = try opacities(of: capsule)
    let outline = alphas[Int(minus.frame.midX)]
    // + is filled, and − and restart beside it aren't.
    #expect(alphas[Int(plus.frame.midX)] > outline)
    #expect(alphas[Int(restart.frame.midX)] == outline)
    // The fill goes out to the edges of the segment, and the gaps beside it show the outline alone, with no hairline,
    // as in a segmented control.
    #expect(alphas[Int(plus.frame.minX)] == alphas[Int(plus.frame.midX)])
    #expect(alphas[Int(plus.frame.maxX) - 1] == alphas[Int(plus.frame.midX)])
    #expect(alphas[Int(plus.frame.minX) - 1] == outline)
    #expect(alphas[Int(plus.frame.maxX)] == outline)
    // AppKit turns the highlight off as the pointer leaves the button during the press, which then doesn't click it.
    // The fill goes with it, and the hairlines come back.
    plus.highlight(false)
    let unpressed = try opacities(of: capsule)
    #expect(try visibleSegments(of: capsule).count == 3)

    // A tick disables − during a press as the countdown crosses a minute, and its cell stays highlighted until the
    // release. A disabled button isn't filled.
    minus.highlight(true)
    minus.isEnabled = false
    try #require(minus.isHighlighted)
    #expect(try opacities(of: capsule) == unpressed)
}

@MainActor @Test func onlyTheChevronIsFilledWhileItsListIsOpen() throws {
    let header = header()
    show(working, in: header)
    try #require(header.view).layoutSubtreeIfNeeded()
    let pause = try #require(button(named: "Pause Reminders", in: header))
    let chevron = try #require(button(named: "Pause duration", in: header))
    let plus = try #require(button(named: "Add a minute", in: header))
    let capsule = try #require(pause.superview)
    let countdownControls = try #require(plus.superview)
    // The hairline is in the gap before whichever button is on the right.
    let hairline = Int(max(pause.frame.minX, chevron.frame.minX)) - 1
    let closed = try opacities(of: capsule)
    let countdownControlsClosed = try opacities(of: countdownControls)
    #expect(closed[hairline] != closed[Int(pause.frame.midX)])

    // An app that reads the menu through accessibility opens the list without showing it, and highlights nothing in
    // it, so the chevron isn't filled.
    header.menuWillOpen(header.pauseDurations)
    #expect(try opacities(of: capsule) == closed)
    header.menu(header.pauseDurations, willHighlight: nil)
    #expect(try opacities(of: capsule) == closed)
    header.menuDidClose(header.pauseDurations)
    // Nor is it filled for an app that kept the row's element and asks to show the list while the row isn't in a
    // window, as once the menu has closed, or the chevron would still be filled as the menu next opens.
    #expect(!header.accessibilityPerformShowMenu())
    #expect(try opacities(of: capsule) == closed)

    // → opens the list with its first length highlighted. The app lists the lengths. There's no pointer on the row
    // here, as there isn't once the pointer is in the list, which is another window, so the fill is for the open list
    // alone.
    let length = header.pauseDurations.addItem(withTitle: "For 30 Minutes", action: nil, keyEquivalent: "")
    header.menu(header.pauseDurations, willHighlight: length)
    let open = try opacities(of: capsule)
    #expect(open[Int(chevron.frame.midX)] > closed[Int(chevron.frame.midX)])
    #expect(open[Int(pause.frame.midX)] == closed[Int(pause.frame.midX)])
    // The hairline beside the chevron gives way to the outline, as beside a pressed button.
    #expect(open[hairline] == open[Int(pause.frame.midX)])
    // Pressing the chevron adds a second layer of the fill, as on any button.
    chevron.highlight(true)
    #expect(try opacities(of: capsule)[Int(chevron.frame.midX)] > open[Int(chevron.frame.midX)])
    chevron.highlight(false)
    // The chevron is the row's only highlight, also beside a pressed +.
    plus.highlight(true)
    #expect(try opacities(of: countdownControls) == countdownControlsClosed)
    plus.highlight(false)

    // Once the list closes, the chevron is as before.
    header.menuDidClose(header.pauseDurations)
    #expect(try opacities(of: capsule) == closed)
}
