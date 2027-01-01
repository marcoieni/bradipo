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

/// The index of the break action in `breakActionMenu()`'s menu, between an item above it and one below, as in the
/// status menu.
private let breakActionIndex = 1

/// A menu with the break action's items, which send to `actions`, as the status menu's send to the app.
@MainActor private func breakActionMenu() -> (menu: NSMenu, items: BreakActionItems) {
    // An item with a subtitle reads the app's layout direction.
    _ = NSApplication.shared
    let items = BreakActionItems(target: actions, take: #selector(BreakActions.takeBreak(_:)),
                                 stop: #selector(BreakActions.stopBreak))
    let menu = NSMenu()
    menu.addItem(.separator())
    items.add(to: menu)
    menu.addItem(NSMenuItem(title: "Take a Long Break Early", action: nil, keyEquivalent: ""))
    return (menu, items)
}

/// Shows `timer` in the items, as each render does, also every second while the menu is open.
@MainActor private func show(_ timer: BreakTimer, in items: BreakActionItems) {
    items.update(timer: timer, text: StatusText(for: timer, meetingCause: nil, nextWorkingHoursBoundary: nil,
                                                at: mondayAfternoon, in: rome))
}

/// The item in the break action's place in `menu`, the one that a click or Return can choose there.
@MainActor private func breakAction(in menu: NSMenu) -> NSMenuItem {
    menu.item(at: breakActionIndex)!
}

@MainActor @Test func betweenBreaksTheMenuTakesTheNextBreakAndDuringOneItStopsIt() {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    show(timer, in: items)
    let take = breakAction(in: menu)
    #expect(take === items.take)
    #expect(take.title == "Take a Short Break")
    #expect(take.subtitle == "2 before the long break")
    #expect(take.action == #selector(BreakActions.takeBreak(_:)))
    #expect(take.isEnabled)
    // The stop isn't in the menu, hidden or not, so neither the keyboard nor the pointer can choose it.
    #expect(items.stop.menu == nil)
    #expect(menu.numberOfItems == 3)

    timer.tick(at: 20, activity: .active)
    show(timer, in: items)
    // The stop takes the take's place, and the take leaves the menu.
    let stop = breakAction(in: menu)
    #expect(stop === items.stop)
    #expect(stop.title == "Stop Short Break")
    #expect(stop.subtitle == "1 before the long break")
    #expect(stop.action == #selector(BreakActions.stopBreak))
    // A break can't be taken during one, but it can be stopped.
    #expect(stop.isEnabled)
    #expect(items.take.menu == nil)
    #expect(menu.numberOfItems == 3)

    timer.tick(at: 25, activity: .active)
    show(timer, in: items)
    // Once the break has run out, the take is back in the same place.
    #expect(breakAction(in: menu) === items.take)
    #expect(items.stop.menu == nil)
    #expect(menu.numberOfItems == 3)
}

@MainActor @Test func whileRemindersArePausedTheMenuGreysOutTakingABreak() {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.setManuallyPaused(true, at: 1)
    show(timer, in: items)
    let take = breakAction(in: menu)
    #expect(take.title == "Take a Short Break")
    #expect(!take.isEnabled)
}

@MainActor @Test func duringAStrictBreakTheMenuGreysOutStoppingIt() {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.strictBreaks = true
    timer.tick(at: 20, activity: .active)
    show(timer, in: items)
    let stop = breakAction(in: menu)
    #expect(stop.title == "Stop Short Break")
    #expect(stop.subtitle == "Strict breaks can't be stopped")
    #expect(!stop.isEnabled)

    // The next break isn't strict, so the same item stops it.
    timer.strictBreaks = false
    timer.tick(at: 25, activity: .active)
    show(timer, in: items)
    timer.tick(at: 45, activity: .active)
    show(timer, in: items)
    #expect(breakAction(in: menu) === stop)
    #expect(stop.isEnabled)
}

// AppKit sends a chosen item's action only once the menu has faded out, about half a second after the choice, and it
// sends the action that the item has by then. The open menu renders every second, so a break can start or end in
// between. These tests check that the item that was chosen keeps its action through that render, as the item for the
// next phase takes its place. That the action then does nothing is up to the timer: `BreakTimer.startBreak` during a
// break, and `BreakTimer.endBreak` between breaks.

@MainActor @Test func aTakeChosenJustAsABreakComesDueKeepsItsAction() {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 19, activity: .active)
    show(timer, in: items)
    // Take a Short Break is chosen with a second to go.
    let chosen = breakAction(in: menu)
    // The break comes due before the menu has faded out.
    timer.tick(at: 20, activity: .active)
    show(timer, in: items)
    // The chosen item's action is still the take, rather than the stop, which would end the break that has just
    // started.
    #expect(chosen.action == #selector(BreakActions.takeBreak(_:)))
    // For the next choice, Stop Short Break is in its place.
    #expect(breakAction(in: menu).action == #selector(BreakActions.stopBreak))
}

@MainActor @Test func aStopChosenJustAsTheBreakRunsOutKeepsItsAction() {
    let (menu, items) = breakActionMenu()
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 24, activity: .active)
    show(timer, in: items)
    // Stop Short Break is chosen at 0:01.
    let chosen = breakAction(in: menu)
    // The break runs out before the menu has faded out.
    timer.tick(at: 25, activity: .active)
    show(timer, in: items)
    // The chosen item's action is still the stop, rather than the take, which would start a whole new break, with its
    // banner and its scripts.
    #expect(chosen.action == #selector(BreakActions.stopBreak))
    // For the next choice, Take a Short Break is in its place.
    #expect(breakAction(in: menu).action == #selector(BreakActions.takeBreak(_:)))
}
