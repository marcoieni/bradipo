import AppKit
import BradipoCore
import Testing
@testable import bradipo

/// What the items send, which the tests tell apart by their selectors.
@MainActor private final class BreakActions: NSObject {
    @objc func takeBreak(_ sender: NSMenuItem) {}
    @objc func stopBreak() {}
}

/// An item holds its target weakly, so it lives as long as the tests.
@MainActor private let actions = BreakActions()

/// A menu with the break action's items, which send to `actions`, as the status menu's send to the app.
@MainActor private func breakActionMenu() -> (menu: NSMenu, items: BreakActionItems) {
    // An item with a subtitle reads the app's layout direction.
    _ = NSApplication.shared
    let items = BreakActionItems(target: actions, take: #selector(BreakActions.takeBreak(_:)),
                                 stop: #selector(BreakActions.stopBreak))
    let menu = NSMenu()
    items.add(to: menu)
    return (menu, items)
}

/// Shows `timer` in the items, as each render does, also every second while the menu is open.
@MainActor private func show(_ timer: BreakTimer, in items: BreakActionItems) {
    items.update(timer: timer, text: StatusText(for: timer, meetingCause: nil, nextWorkingHoursBoundary: nil,
                                                at: mondayAfternoon, in: rome))
}

/// The item of `menu` that shows, the only one that a click or Return can choose.
@MainActor private func shownItem(in menu: NSMenu) throws -> NSMenuItem {
    let shown = menu.items.filter { !$0.isHidden }
    try #require(shown.count == 1)
    return shown[0]
}

@MainActor @Test func betweenBreaksTheMenuTakesTheNextBreakAndDuringOneItStopsIt() throws {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    show(timer, in: items)
    let take = try shownItem(in: menu)
    #expect(take.title == "Take a Short Break")
    #expect(take.subtitle == "2 before the long break")
    #expect(take.action == #selector(BreakActions.takeBreak(_:)))
    #expect(take.isEnabled)

    timer.tick(at: 20, activity: .active)
    show(timer, in: items)
    let stop = try shownItem(in: menu)
    #expect(stop.title == "Stop Short Break")
    #expect(stop.subtitle == "1 before the long break")
    #expect(stop.action == #selector(BreakActions.stopBreak))
    // A break can't be taken during one, but it can be stopped.
    #expect(stop.isEnabled)
}

@MainActor @Test func whileRemindersArePausedTheMenuGreysOutTakingABreak() throws {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.setManuallyPaused(true, at: 1)
    show(timer, in: items)
    let take = try shownItem(in: menu)
    #expect(take.title == "Take a Short Break")
    #expect(!take.isEnabled)
}

// AppKit sends a chosen item's action only once the menu has faded out, about half a second after the choice, and it
// sends the action that the item has by then. The open menu renders every second, so a break can start or end in
// between, and the item that was chosen has to keep its action through that render.

@MainActor @Test func takingABreakChosenJustAsOneComesDueStillSendsTheTake() throws {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 19, activity: .active)
    show(timer, in: items)
    // Take a Short Break is chosen with a second to go.
    let chosen = try shownItem(in: menu)
    // The break comes due before the menu has faded out.
    timer.tick(at: 20, activity: .active)
    show(timer, in: items)
    // The item sends the take, which does nothing during the break, and not the stop, which would end the break that
    // has just started.
    #expect(chosen.action == #selector(BreakActions.takeBreak(_:)))
    // For the next choice, Stop Short Break is in its place.
    #expect(try shownItem(in: menu).action == #selector(BreakActions.stopBreak))
}

@MainActor @Test func stoppingABreakChosenJustAsItRunsOutStillSendsTheStop() throws {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 24, activity: .active)
    show(timer, in: items)
    // Stop Short Break is chosen at 0:01.
    let chosen = try shownItem(in: menu)
    // The break runs out before the menu has faded out.
    timer.tick(at: 25, activity: .active)
    show(timer, in: items)
    // The item sends the stop, which does nothing between breaks, and not the take, which would start a whole new
    // break, with its banner and its scripts.
    #expect(chosen.action == #selector(BreakActions.stopBreak))
    // For the next choice, Take a Short Break is in its place.
    #expect(try shownItem(in: menu).action == #selector(BreakActions.takeBreak(_:)))
}
