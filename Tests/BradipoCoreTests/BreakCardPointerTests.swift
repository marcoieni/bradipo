import BradipoCore
import CoreGraphics
import Testing

private typealias Button = BreakCardPointer.Button

/// Where a banner of its natural size draws its buttons, from its top-left corner: Snooze and its arrow as one
/// capsule with a hairline between them, then Stop as another, then the buttons that take and add a minute and the one
/// that restarts the break as a third, with a hairline between each two.
private let frames: [Button: CGRect] = [
    .snooze: CGRect(x: 62, y: 12, width: 128, height: 34),
    .snoozeFor: CGRect(x: 191, y: 12, width: 29, height: 34),
    .stop: CGRect(x: 226, y: 12, width: 56, height: 34),
    .removeMinute: CGRect(x: 288, y: 12, width: 33, height: 34),
    .addMinute: CGRect(x: 322, y: 12, width: 33, height: 34),
    .restart: CGRect(x: 356, y: 12, width: 33, height: 34),
]
private let onSnooze = CGPoint(x: 126, y: 29)
private let onArrow = CGPoint(x: 205, y: 29)
private let onStop = CGPoint(x: 254, y: 29)
private let onAddMinute = CGPoint(x: 338, y: 29)
/// On the sloth, left of the buttons.
private let onSloth = CGPoint(x: 29, y: 29)

/// Where `point` on the banner is on screen, for a banner whose top-left corner is at (800, 1000). The banner measures
/// down from its top, and AppKit measures the screen up from its bottom. The moves only need a place on screen to tell
/// where the pointer is from where it rested as the banner came up.
private func onScreen(_ point: CGPoint) -> CGPoint {
    CGPoint(x: 800 + point.x, y: 1000 - point.y)
}

/// A place on screen off the banner.
private let offBanner = CGPoint(x: 500, y: 300)

private extension BreakCardPointer {
    /// The pointer moved to `point` on the banner, or off the banner, where there's no point.
    ///
    /// Every move off the banner lands on `offBanner`. So for a banner that came up with the pointer there, such a move
    /// would look like the pointer at rest.
    mutating func moved(to point: CGPoint?) {
        moved(to: point, onScreen: point.map(onScreen) ?? offBanner, over: frames)
    }

    /// A press began at `point`, as a click of its own, not on a resize handle.
    mutating func pressBegan(at point: CGPoint) {
        pressBegan(at: point, onResizeHandle: false, repeatsClick: false, over: frames)
    }
}

/// A pointer that has moved onto the banner, so the banner shows its buttons.
private var onBanner: BreakCardPointer {
    var pointer = BreakCardPointer()
    pointer.moved(to: onSloth)
    return pointer
}

@Test func aBannerShowsItsPhraseUntilThePointerMovesOntoIt() {
    var pointer = BreakCardPointer()
    // The pointer is somewhere else as the banner comes up.
    pointer.appears(withPointerAt: CGPoint(x: 100, y: 100))
    // It moves, but not onto the banner.
    pointer.moved(to: nil)
    #expect(!pointer.isOver)
    pointer.moved(to: onSloth)
    #expect(pointer.isOver)
    // Off the banner again, the phrase comes back.
    pointer.moved(to: nil)
    #expect(!pointer.isOver)
}

@Test func aBannerThatComesUpUnderAPointerAtRestShowsItsPhraseUntilThePointerMoves() {
    var pointer = BreakCardPointer()
    // The pointer rests where Snooze will be as the banner comes up.
    pointer.appears(withPointerAt: onScreen(onSnooze))
    // AppKit then tells the banner that the pointer entered it, though it hasn't moved. The banner shows its phrase,
    // so a click there, meant for whatever was under the pointer before, doesn't snooze the break.
    pointer.moved(to: onSnooze, onScreen: onScreen(onSnooze), over: frames)
    #expect(!pointer.isOver)
    #expect(pointer.hovered == nil)
    // Moved by as little as a point, the pointer brings up the buttons, and marks the one it's on.
    let nextToIt = CGPoint(x: onSnooze.x + 1, y: onSnooze.y)
    pointer.moved(to: nextToIt)
    #expect(pointer.isOver)
    #expect(pointer.hovered == .snooze)
}

@Test func aPointerThatHasMovedIsOnTheBannerAlsoWhereItRested() {
    var pointer = BreakCardPointer()
    pointer.appears(withPointerAt: onScreen(onSnooze))
    pointer.moved(to: nil)
    // Back where it was as the banner came up, the pointer has moved there, so the buttons show.
    pointer.moved(to: onSnooze)
    #expect(pointer.isOver)
    #expect(pointer.hovered == .snooze)
}

@Test func thePointerMarksTheButtonItIsOn() {
    var pointer = BreakCardPointer()
    pointer.moved(to: onSnooze)
    #expect(pointer.hovered == .snooze)
    pointer.moved(to: onArrow)
    #expect(pointer.hovered == .snoozeFor)
    pointer.moved(to: onStop)
    #expect(pointer.hovered == .stop)
    pointer.moved(to: onSloth)
    #expect(pointer.hovered == nil)
    pointer.moved(to: onStop)
    pointer.moved(to: nil)
    #expect(pointer.hovered == nil)
}

@Test func aPressLetGoOnItsButtonClicksIt() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressed == .stop)
    // Let go a little off where it was pressed, still on Stop.
    #expect(pointer.pressEnded(at: CGPoint(x: 257, y: 31), over: frames) == .stop)
    #expect(pointer.pressed == nil)
    // The pointer is still on the button, which stays marked.
    #expect(pointer.hovered == .stop)
}

@Test func aPressOnTheArrowClicksTheArrowNotSnooze() {
    var pointer = onBanner
    pointer.pressBegan(at: onArrow)
    #expect(pointer.pressEnded(at: onArrow, over: frames) == .snoozeFor)
}

@Test func aPressLetGoOnAnotherButtonClicksNeither() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressEnded(at: onSnooze, over: frames) == nil)
    #expect(pointer.pressed == nil)
}

@Test func aPressLetGoOffTheBannerClicksNothing() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressEnded(at: nil, over: frames) == nil)
    #expect(!pointer.isOver)
}

@Test func aPressBesideTheButtonsClicksNothing() {
    var pointer = onBanner
    pointer.pressBegan(at: onSloth)
    #expect(pointer.pressed == nil)
    // Sliding onto a button before letting go doesn't click it either: the press didn't begin on it.
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aPressBeforeThePointerHasMovedOntoTheBannerPressesNoButton() {
    var pointer = BreakCardPointer()
    // The banner came up under a pointer at rest, right where Stop will be, and still shows its phrase there.
    pointer.appears(withPointerAt: onScreen(onStop))
    // AppKit says the pointer entered the banner, as it does for one that comes up under it.
    pointer.moved(to: onStop, onScreen: onScreen(onStop), over: frames)
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressed == nil)
    // The press brings up the buttons, as moving the pointer would have.
    #expect(pointer.isOver)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)

    // With the buttons showing, the next click of its own there is Stop's.
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressEnded(at: onStop, over: frames) == .stop)
}

@Test func aDoubleClickOnABannerThatShowsItsPhrasePressesNoButton() {
    var pointer = BreakCardPointer()
    // The banner came up under a pointer at rest, right where Stop will be, as the person double-clicked what was
    // there before.
    pointer.appears(withPointerAt: onScreen(onStop))
    pointer.moved(to: onStop, onScreen: onScreen(onStop), over: frames)
    // The first click brings up the buttons, and presses none.
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
    // The second lands on Stop, which shows now. It's still part of the double-click, so it doesn't end the break.
    pointer.pressBegan(at: onStop, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressed == nil)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aQuickClickAfterOneThatPressedNoButtonClicksTheButtonItIsOn() {
    var pointer = onBanner
    // With the buttons showing, a press near the right end of Stop, whose capsule reaches x = 282, is let go just past
    // it. That's 2 points from where it was pressed, too little to drag the banner, so it's a click that misses Stop.
    let nearStopsEnd = CGPoint(x: 281, y: 29)
    pointer.pressBegan(at: nearStopsEnd)
    #expect(pointer.pressEnded(at: CGPoint(x: 283, y: 29), over: frames) == nil)
    // The person clicks Stop again, quickly enough for a double-click. The clicks began on buttons that showed, so
    // this one is meant for Stop. Stop and Snooze take the banner away, and the arrow opens its menu, so a quick click
    // on the banner after one on them follows one that missed.
    pointer.pressBegan(at: nearStopsEnd, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressed == .stop)
    #expect(pointer.pressEnded(at: nearStopsEnd, over: frames) == .stop)
}

@Test func quickClicksOnAMinuteButtonThatShowsEachClickIt() {
    var pointer = onBanner
    // Adding a minute leaves the banner up, so a person who wants a few more clicks the button again and again, as
    // quickly as a double-click or a triple-click. The clicks began on buttons that showed, so each adds a minute.
    pointer.pressBegan(at: onAddMinute)
    #expect(pointer.pressEnded(at: onAddMinute, over: frames) == .addMinute)
    pointer.pressBegan(at: onAddMinute, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressEnded(at: onAddMinute, over: frames) == .addMinute)
    pointer.pressBegan(at: onAddMinute, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressEnded(at: onAddMinute, over: frames) == .addMinute)
}

@Test func aQuickClickThatComesBackToTheBannerClicksTheButtonItIsOn() {
    var pointer = BreakCardPointer()
    // The banner came up under a pointer at rest, right where Stop will be. A click there brings up the buttons, and
    // presses none.
    pointer.appears(withPointerAt: onScreen(onStop))
    pointer.moved(to: onStop, onScreen: onScreen(onStop), over: frames)
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
    // The pointer leaves the banner to click something else, and comes back onto Stop.
    pointer.moved(to: nil)
    pointer.moved(to: onStop)
    // A click there, quickly after the one somewhere else, repeats that one. It isn't one of the clicks that landed
    // on the phrase, so it's meant for Stop, which showed as the pointer came back.
    pointer.pressBegan(at: onStop, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressed == .stop)
    #expect(pointer.pressEnded(at: onStop, over: frames) == .stop)
}

@Test func aTripleClickOnABannerThatComesUpAfterItsFirstClickPressesNoButton() {
    var pointer = BreakCardPointer()
    // The banner came up under a pointer at rest, right where Stop will be, just after the first click of a
    // triple-click on what was there before.
    pointer.appears(withPointerAt: onScreen(onStop))
    pointer.moved(to: onStop, onScreen: onScreen(onStop), over: frames)
    // The second click is the first that lands on the banner. It repeats a click, and brings up the buttons on the
    // banner that shows its phrase, pressing none.
    pointer.pressBegan(at: onStop, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
    // The third lands on Stop, which shows now. It's still part of the triple-click, so it doesn't end the break.
    pointer.pressBegan(at: onStop, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressed == nil)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

// Where the buttons always show, the banner's view says where each press is before it begins.
@Test func aPressWithNoMoveBeforeItPressesAButtonThatAlwaysShows() {
    var pointer = BreakCardPointer()
    // The banner came up with the pointer somewhere else, which then presses Stop without a move, as a touch does.
    pointer.appears(withPointerAt: offBanner)
    pointer.moved(to: onStop)
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressed == .stop)
    #expect(pointer.pressEnded(at: onStop, over: frames) == .stop)
}

@Test func aPressUnderAPointerAtRestPressesNoButtonThatAlwaysShows() {
    var pointer = BreakCardPointer()
    // The banner came up under the pointer, right where Stop shows. A double-click there was meant for what was under
    // the pointer before, also though the view says where each press is.
    pointer.appears(withPointerAt: onScreen(onStop))
    pointer.moved(to: onStop)
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressed == nil)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
    pointer.moved(to: onStop)
    pointer.pressBegan(at: onStop, onResizeHandle: false, repeatsClick: true, over: frames)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
    // The next click of its own is Stop's.
    pointer.moved(to: onStop)
    pointer.pressBegan(at: onStop)
    #expect(pointer.pressEnded(at: onStop, over: frames) == .stop)
}

@Test func aPressOnABannerThatCameUpUnderAPointerAtRestEndsTheRest() {
    var pointer = BreakCardPointer()
    // The banner came up under a pointer at rest on Stop. A click there brings up the buttons.
    pointer.appears(withPointerAt: onScreen(onStop))
    pointer.pressBegan(at: onStop)
    _ = pointer.pressEnded(at: onStop, over: frames)
    #expect(pointer.isOver)
    // The banner then moves away from under the still pointer, as when its place is reset, and AppKit says the
    // pointer left it. The pointer is still where it rested as the banner came up, but after the press that's no
    // rest to ignore any more, so the banner shows its phrase again.
    pointer.moved(to: nil, onScreen: onScreen(onStop), over: frames)
    #expect(!pointer.isOver)
}

@Test func aPressOnAResizeHandlePressesNoButton() {
    var pointer = onBanner
    // On a banner shrunk until a button reaches its edge, the edge resizes.
    pointer.pressBegan(at: onStop, onResizeHandle: true, repeatsClick: false, over: frames)
    #expect(pointer.pressed == nil)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aPressThatTurnsIntoADragClicksNothing() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop)
    pointer.dragBegan()
    #expect(pointer.pressed == nil)
    // The banner moved under the pointer, so it's let go on Stop, which mustn't end the break.
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aBannerThatIsDraggedMarksNoButton() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop)
    #expect(pointer.hovered == .stop)
    pointer.dragBegan()
    #expect(pointer.hovered == nil)
    pointer.moved(to: onSnooze)
    #expect(pointer.hovered == nil)
    // Once it's let go, the button under the pointer is marked again.
    _ = pointer.pressEnded(at: onStop, over: frames)
    #expect(pointer.hovered == .stop)
}

@Test func aBannerThatIsHeldKeepsItsButtons() {
    var pointer = onBanner
    pointer.pressBegan(at: onSloth)
    pointer.dragBegan()
    // The pointer can run ahead of the banner it drags.
    pointer.moved(to: nil)
    #expect(pointer.isOver)
    _ = pointer.pressEnded(at: nil, over: frames)
    #expect(!pointer.isOver)
}

@Test func theCornersThatACapsuleRoundsOffAreNotTheButton() {
    // Stop's frame starts at (226, 12), and its capsule's ends are half circles of 17 points.
    #expect(BreakCardPointer.button(at: CGPoint(x: 228, y: 14), in: frames) == nil)
    #expect(BreakCardPointer.button(at: CGPoint(x: 280, y: 44), in: frames) == nil)
    // Halfway up, the capsule reaches its frame's edge.
    #expect(BreakCardPointer.button(at: CGPoint(x: 227, y: 29), in: frames) == .stop)
    // Away from the ends, it's as tall as its frame.
    #expect(BreakCardPointer.button(at: CGPoint(x: 254, y: 13), in: frames) == .stop)
}

@Test func snoozeAndItsArrowAreTheTwoEndsOfOneCapsule() {
    // The capsule's round ends are Snooze's left one and the arrow's right one.
    #expect(BreakCardPointer.button(at: CGPoint(x: 64, y: 14), in: frames) == nil)
    #expect(BreakCardPointer.button(at: CGPoint(x: 218, y: 14), in: frames) == nil)
    // Where the two meet, both are square.
    #expect(BreakCardPointer.button(at: CGPoint(x: 188, y: 14), in: frames) == .snooze)
    #expect(BreakCardPointer.button(at: CGPoint(x: 193, y: 14), in: frames) == .snoozeFor)
}

@Test func theButtonsThatTakeAndAddAMinuteAndRestartAreThePartsOfOneCapsule() {
    // The capsule's round ends are the left one of the button that takes a minute, and the right one of restart.
    #expect(BreakCardPointer.button(at: CGPoint(x: 290, y: 14), in: frames) == nil)
    #expect(BreakCardPointer.button(at: CGPoint(x: 387, y: 14), in: frames) == nil)
    // The button that adds a minute is in the middle, so it has no round end. A point as far into its top-right corner
    // as the first one above is into the capsule's top-left corner is on it.
    #expect(BreakCardPointer.button(at: CGPoint(x: 353, y: 14), in: frames) == .addMinute)
    // Where each two meet, both are square.
    #expect(BreakCardPointer.button(at: CGPoint(x: 320, y: 14), in: frames) == .removeMinute)
    #expect(BreakCardPointer.button(at: CGPoint(x: 323, y: 14), in: frames) == .addMinute)
    #expect(BreakCardPointer.button(at: CGPoint(x: 357, y: 14), in: frames) == .restart)
}

@Test func theHairlineBetweenSnoozeAndItsArrowIsNeither() {
    #expect(BreakCardPointer.button(at: CGPoint(x: 190.5, y: 29), in: frames) == nil)
}

@Test func theHairlinesBetweenTheButtonsThatTakeAndAddAMinuteAndRestartAreNoneOfThem() {
    #expect(BreakCardPointer.button(at: CGPoint(x: 321.5, y: 29), in: frames) == nil)
    #expect(BreakCardPointer.button(at: CGPoint(x: 355.5, y: 29), in: frames) == nil)
}

@Test func withoutItsArrowSnoozeIsACapsuleOfItsOwn() {
    // Outside working hours, a snooze has no length to choose, so the arrow isn't drawn.
    let withoutArrow: [Button: CGRect] = [
        .snooze: CGRect(x: 62, y: 12, width: 86, height: 34),
        .stop: CGRect(x: 154, y: 12, width: 56, height: 34),
    ]
    #expect(BreakCardPointer.button(at: CGPoint(x: 146, y: 14), in: withoutArrow) == nil)
    #expect(BreakCardPointer.button(at: CGPoint(x: 146, y: 29), in: withoutArrow) == .snooze)
}

@Test func aBannerOfAnotherSizeHasItsButtonsWhereItDrawsThem() {
    // Dragged to twice its size, a banner draws everything twice as large, capsule ends included.
    let doubled: [Button: CGRect] = [
        .snooze: CGRect(x: 124, y: 24, width: 256, height: 68),
        .snoozeFor: CGRect(x: 382, y: 24, width: 58, height: 68),
        .stop: CGRect(x: 452, y: 24, width: 112, height: 68),
    ]
    #expect(BreakCardPointer.button(at: CGPoint(x: 508, y: 58), in: doubled) == .stop)
    // Six points into the corner of Stop's frame would be on a capsule with ends of 17 points, as at the natural
    // size. This one's ends are twice as round.
    #expect(BreakCardPointer.button(at: CGPoint(x: 458, y: 30), in: doubled) == nil)
    // Where Stop is at the natural size, this banner draws Snooze.
    #expect(BreakCardPointer.button(at: onStop, in: doubled) == .snooze)
}
