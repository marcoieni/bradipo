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

/// Whether `list` holds the lengths to snooze the break for. They're listed as the list opens.
@MainActor private func listsSnoozeLengths(_ list: NSMenu, in header: TimerMenuHeader) -> Bool {
    header.menuNeedsUpdate(list)
    return list.items.contains { $0.action == #selector(MenuActions.snoozeForLength(_:)) }
}

/// The 20-minute work interval that bradipo starts with.
private var working: BreakTimer { BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0) }

/// A break after that interval, which leaves several lengths to snooze it for.
private var resting: BreakTimer {
    var timer = working
    timer.startBreak(at: 0, activity: .active)
    return timer
}

@MainActor @Test func duringABreakTheRowsListHasTheLengthsToSnoozeFor() throws {
    let header = header()
    show(resting, in: header)
    let list = try #require(header.submenu)
    #expect(list !== header.pauseDurations)
    #expect(listsSnoozeLengths(list, in: header))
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
    // button among the row's controls instead.
    #expect(!header.isAccessibilitySelectorAllowed(#selector(NSMenuItem.accessibilityPerformPress)))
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

    header.menuDidClose(header.pauseDurations)
    // The row swaps the list once AppKit is done closing the old one, on the next pass of the run loop. Without
    // that, the old list stayed until the next update, which an indefinite pause never brings.
    RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
    let list = try #require(header.submenu)
    #expect(list !== header.pauseDurations)
    #expect(listsSnoozeLengths(list, in: header))
}
