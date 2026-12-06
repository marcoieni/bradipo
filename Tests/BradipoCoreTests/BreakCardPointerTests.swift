import BradipoCore
import CoreGraphics
import Testing

private typealias Button = BreakCardPointer.Button

/// Where a banner of its natural size draws its buttons, from its top-left corner: Snooze and its arrow as one
/// capsule with a hairline between them, then Stop as another, then the buttons that take and add a minute as a third
/// with a hairline between them.
private let frames: [Button: CGRect] = [
    .snooze: CGRect(x: 62, y: 12, width: 128, height: 34),
    .snoozeFor: CGRect(x: 191, y: 12, width: 29, height: 34),
    .stop: CGRect(x: 226, y: 12, width: 56, height: 34),
    .removeMinute: CGRect(x: 288, y: 12, width: 33, height: 34),
    .addMinute: CGRect(x: 322, y: 12, width: 33, height: 34),
]
private let onSnooze = CGPoint(x: 126, y: 29)
private let onArrow = CGPoint(x: 205, y: 29)
private let onStop = CGPoint(x: 254, y: 29)
/// On the sloth, left of the buttons.
private let onSloth = CGPoint(x: 29, y: 29)

/// A pointer that has moved onto the banner, so the banner shows its buttons.
private var onBanner: BreakCardPointer {
    var pointer = BreakCardPointer()
    pointer.moved(to: onSloth, over: frames)
    return pointer
}

@Test func aBannerShowsItsPhraseUntilThePointerMovesOntoIt() {
    var pointer = BreakCardPointer()
    // A banner that comes up under a pointer at rest is told of no move.
    #expect(!pointer.isOver)
    pointer.moved(to: onSloth, over: frames)
    #expect(pointer.isOver)
    // Off the banner again, the phrase comes back.
    pointer.moved(to: nil, over: frames)
    #expect(!pointer.isOver)
}

@Test func thePointerMarksTheButtonItIsOn() {
    var pointer = BreakCardPointer()
    pointer.moved(to: onSnooze, over: frames)
    #expect(pointer.hovered == .snooze)
    pointer.moved(to: onArrow, over: frames)
    #expect(pointer.hovered == .snoozeFor)
    pointer.moved(to: onStop, over: frames)
    #expect(pointer.hovered == .stop)
    pointer.moved(to: onSloth, over: frames)
    #expect(pointer.hovered == nil)
    pointer.moved(to: onStop, over: frames)
    pointer.moved(to: nil, over: frames)
    #expect(pointer.hovered == nil)
}

@Test func aPressLetGoOnItsButtonClicksIt() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    #expect(pointer.pressed == .stop)
    // Let go a little off where it was pressed, still on Stop.
    #expect(pointer.pressEnded(at: CGPoint(x: 257, y: 31), over: frames) == .stop)
    #expect(pointer.pressed == nil)
    // The pointer is still on the button, which stays marked.
    #expect(pointer.hovered == .stop)
}

@Test func aPressOnTheArrowClicksTheArrowNotSnooze() {
    var pointer = onBanner
    pointer.pressBegan(at: onArrow, onResizeHandle: false, over: frames)
    #expect(pointer.pressEnded(at: onArrow, over: frames) == .snoozeFor)
}

@Test func aPressLetGoOnAnotherButtonClicksNeither() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    #expect(pointer.pressEnded(at: onSnooze, over: frames) == nil)
    #expect(pointer.pressed == nil)
}

@Test func aPressLetGoOffTheBannerClicksNothing() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    #expect(pointer.pressEnded(at: nil, over: frames) == nil)
    #expect(!pointer.isOver)
}

@Test func aPressBesideTheButtonsClicksNothing() {
    var pointer = onBanner
    pointer.pressBegan(at: onSloth, onResizeHandle: false, over: frames)
    #expect(pointer.pressed == nil)
    // Sliding onto a button before letting go doesn't click it either: the press didn't begin on it.
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aPressBeforeThePointerHasMovedOntoTheBannerPressesNoButton() {
    // The banner came up under a pointer at rest, right where Stop will be, and still shows its phrase there.
    var pointer = BreakCardPointer()
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    #expect(pointer.pressed == nil)
    // The press brings up the buttons, as moving the pointer would have.
    #expect(pointer.isOver)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)

    // With the buttons showing, the next click there is Stop's.
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    #expect(pointer.pressEnded(at: onStop, over: frames) == .stop)
}

@Test func aPressOnAResizeHandlePressesNoButton() {
    var pointer = onBanner
    // On a banner shrunk until a button reaches its edge, the edge resizes.
    pointer.pressBegan(at: onStop, onResizeHandle: true, over: frames)
    #expect(pointer.pressed == nil)
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aPressThatTurnsIntoADragClicksNothing() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    pointer.dragBegan()
    #expect(pointer.pressed == nil)
    // The banner moved under the pointer, so it's let go on Stop, which mustn't end the break.
    #expect(pointer.pressEnded(at: onStop, over: frames) == nil)
}

@Test func aBannerThatIsDraggedMarksNoButton() {
    var pointer = onBanner
    pointer.pressBegan(at: onStop, onResizeHandle: false, over: frames)
    #expect(pointer.hovered == .stop)
    pointer.dragBegan()
    #expect(pointer.hovered == nil)
    pointer.moved(to: onSnooze, over: frames)
    #expect(pointer.hovered == nil)
    // Once it's let go, the button under the pointer is marked again.
    _ = pointer.pressEnded(at: onStop, over: frames)
    #expect(pointer.hovered == .stop)
}

@Test func aBannerThatIsHeldKeepsItsButtons() {
    var pointer = onBanner
    pointer.pressBegan(at: onSloth, onResizeHandle: false, over: frames)
    pointer.dragBegan()
    // The pointer can run ahead of the banner it drags.
    pointer.moved(to: nil, over: frames)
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

@Test func theButtonsThatTakeAndAddAMinuteAreTheTwoEndsOfOneCapsule() {
    // The capsule's round ends are the left one of the button that takes a minute, and the right one of the button
    // that adds one.
    #expect(BreakCardPointer.button(at: CGPoint(x: 290, y: 14), in: frames) == nil)
    #expect(BreakCardPointer.button(at: CGPoint(x: 353, y: 14), in: frames) == nil)
    // Where the two meet, both are square.
    #expect(BreakCardPointer.button(at: CGPoint(x: 320, y: 14), in: frames) == .removeMinute)
    #expect(BreakCardPointer.button(at: CGPoint(x: 323, y: 14), in: frames) == .addMinute)
}

@Test func theHairlineBetweenSnoozeAndItsArrowIsNeither() {
    #expect(BreakCardPointer.button(at: CGPoint(x: 190.5, y: 29), in: frames) == nil)
}

@Test func theHairlineBetweenTheButtonsThatTakeAndAddAMinuteIsNeither() {
    #expect(BreakCardPointer.button(at: CGPoint(x: 321.5, y: 29), in: frames) == nil)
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
