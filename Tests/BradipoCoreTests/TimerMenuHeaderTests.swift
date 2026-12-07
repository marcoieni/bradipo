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

/// Shows `timer` in the row, as each tick does while the menu is open.
@MainActor private func show(_ timer: BreakTimer, in header: TimerMenuHeader) {
    header.update(timer: timer, text: StatusText(for: timer, meetingCause: nil, nextWorkingHoursBoundary: nil,
                                                 at: moment("2026-11-30T14:00:00+01:00"), in: rome))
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
    #expect(lengths.map(\.state) == [.off, .off, .off, .off])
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
        "Remove a minute", "Add a minute", "Snooze Short Break", "Restart Timer",
    ])
}

@MainActor @Test func voiceOverAndVoiceControlKnowTheRowsButtonsByWhatTheyDo() throws {
    let header = header()
    show(resting, in: header)
    // The row lists its buttons' cells, which VoiceOver reads and Voice Control clicks by name. A cell goes by its
    // symbol's own description unless it's named, such as "Utility Alarms (Snooze)" for the snooze button.
    let buttons = (header.accessibilityChildren() ?? []).compactMap { $0 as? NSButtonCell }
    #expect(buttons.map { $0.accessibilityLabel() } == [
        "Remove a minute", "Add a minute", "Snooze Short Break", "Snooze for another length", "Restart Timer",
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
