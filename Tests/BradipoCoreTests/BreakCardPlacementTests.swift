import BradipoCore
import CoreGraphics
import Foundation
import Testing

private extension CGRect {
    /// Saving a size as a scale and multiplying it back can round a length or its anchored edge by a fraction of a point.
    func matches(_ other: CGRect) -> Bool {
        abs(minX - other.minX) < 0.000001 && abs(minY - other.minY) < 0.000001
            && abs(width - other.width) < 0.000001 && abs(height - other.height) < 0.000001
    }
}

/// Placements kept in memory. A suite of `UserDefaults` leaves an empty preferences file behind for every test,
/// even once its domain is removed.
private final class MemoryStore: BreakCardPlacement.Store {
    private var values: [String: Any] = [:]

    func array(forKey defaultName: String) -> [Any]? { values[defaultName] as? [Any] }
    func set(_ value: Any?, forKey defaultName: String) {
        // `UserDefaults` crashes the app on a value that isn't a property list, such as a `CGSize`.
        if let value {
            #expect(PropertyListSerialization.propertyList(value, isValidFor: .binary),
                    "\(type(of: value)) for \(defaultName) isn't a property list")
        }
        // Bridge the value through Foundation, as `UserDefaults` does, so a saved `[CGFloat]` reads back as the
        // `[Double]` a placement reads.
        values[defaultName] = value.map { $0 as AnyObject }
    }
    func removeObject(forKey defaultName: String) { values[defaultName] = nil }
    func dictionaryRepresentation() -> [String: Any] { values }
}

struct BreakCardPlacementTests {
    private let defaults = MemoryStore()
    private let size = CGSize(width: 200, height: 60)

    private func placement(_ display: String, on screen: CGRect) -> BreakCardPlacement {
        BreakCardPlacement(displayID: display, visibleFrame: screen, cardSize: size, defaults: defaults)
    }

    /// A card on the built-in display whose phrase gives it a natural size other than `size`.
    private func phraseCard(_ cardSize: CGSize, on screen: CGRect) -> BreakCardPlacement {
        BreakCardPlacement(displayID: "built-in", visibleFrame: screen, cardSize: cardSize, defaults: defaults)
    }

    @Test func cardPositionFollowsItsDisplayAcrossBreaksAndScreenChanges() {
        let screen = CGRect(x: -1000, y: 80, width: 1000, height: 660)

        let card = placement("external", on: screen)
        #expect(card.savedFrame.origin == CGPoint(x: -600, y: 102))
        let drop = CGPoint(x: -800, y: 530)
        #expect(card.move(to: drop) == drop)
        #expect(placement("external", on: screen).savedFrame.origin == drop)
        #expect(placement("built-in", on: screen).savedFrame.origin == CGPoint(x: -600, y: 102))

        // Keep the quarter-width, three-quarter-height placement after a display rearrangement.
        let changedScreen = CGRect(x: 20, y: -400, width: 600, height: 460)
        let restored = placement("external", on: changedScreen)
        #expect(restored.savedFrame.origin == CGPoint(x: 120, y: -100))

        // Dragging beyond the bottom-right edge should leave the entire card reachable.
        #expect(restored.move(to: CGPoint(x: 900, y: -500)) == CGPoint(x: 420, y: -400))
        #expect(placement("external", on: changedScreen).savedFrame.origin == CGPoint(x: 420, y: -400))
    }

    @Test func resetRestoresCurrentAndDisconnectedDisplays() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let card = placement("built-in", on: screen)
        // A disconnected display has a saved position but no live card to reset.
        defaults.set([1.0, 1.0, 2.0, 2.5], forKey: "breakCardPlacement.external")
        defaults.set(900, forKey: "workSeconds")
        #expect(BreakCardPlacement.canReset(in: defaults))
        _ = card.move(to: CGPoint(x: 10, y: 100))
        _ = card.resize(card.savedFrame, from: .topRight, by: CGVector(dx: 200, dy: 90))

        BreakCardPlacement.resetAll(in: defaults)
        let reconnected = placement("external", on: screen)
        let original = CGRect(x: 400, y: 22, width: 200, height: 60)
        #expect(card.savedFrame == original)
        #expect(reconnected.savedFrame == original)
        #expect(!BreakCardPlacement.canReset(in: defaults))
        #expect(defaults.dictionaryRepresentation()["workSeconds"] as? Int == 900)
    }

    @Test func resetIsAvailableOnlyWhilePositionOrSizeDiffers() {
        let screen = CGRect(x: -815, y: 13, width: 815, height: 641)
        let card = placement("external", on: screen)
        let original = card.savedFrame
        #expect(!BreakCardPlacement.canReset(in: defaults))

        _ = card.move(to: original.offsetBy(dx: 0.5, dy: 0).origin)
        #expect(BreakCardPlacement.canReset(in: defaults))
        _ = card.move(to: original.origin)
        #expect(!BreakCardPlacement.canReset(in: defaults))

        _ = card.resize(original, from: .top, by: CGVector(dx: 0, dy: 10))
        #expect(BreakCardPlacement.canReset(in: defaults))
        _ = card.resize(card.savedFrame, from: .top, by: CGVector(dx: 0, dy: -10))
        #expect(!BreakCardPlacement.canReset(in: defaults))
    }

    @Test(arguments: [
        [2, 0.5, 2, 1], [0.5, -0.1, 1, 1], [.nan, 0.5, 1, 1],
        [0.5, 0.5, 0, 1], [0.5, 0.5, 1, -1], [0.5, 0.5, .nan, 1], [0.5, 0.5, 1, .infinity],
        [0.5, 0.5, 1],
    ] as [[Double]])
    func anInvalidSavedPlacementShowsTheDefaultAndLeavesNothingToReset(values: [Double]) {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // A place off the screen or not a number, a scale that isn't a finite positive number, or too few values: none
        // of them is a placement the app saves.
        defaults.set(values, forKey: "breakCardPlacement.built-in")
        #expect(placement("built-in", on: screen).savedFrame == CGRect(x: 400, y: 22, width: 200, height: 60))
        #expect(!BreakCardPlacement.canReset(in: defaults))
    }

    @Test(arguments: [
        (BreakCardPlacement.ResizeHandle.left, CGRect(x: -570, y: 340, width: 170, height: 60)),
        (.right, CGRect(x: -600, y: 340, width: 230, height: 60)),
        (.bottom, CGRect(x: -600, y: 350, width: 200, height: 50)),
        (.top, CGRect(x: -600, y: 340, width: 200, height: 70)),
        (.bottomLeft, CGRect(x: -570, y: 350, width: 170, height: 50)),
        (.bottomRight, CGRect(x: -600, y: 350, width: 230, height: 50)),
        (.topLeft, CGRect(x: -570, y: 340, width: 170, height: 70)),
        (.topRight, CGRect(x: -600, y: 340, width: 230, height: 70)),
    ])
    func resizeMovesOnlyTheGrabbedEdgesAndPersists(handle: BreakCardPlacement.ResizeHandle, expected: CGRect) {
        let screen = CGRect(x: -1000, y: 40, width: 1000, height: 660)

        // Start from a centered position saved earlier on this display.
        defaults.set([0.5, 0.5, 1.0, 1.0], forKey: "breakCardPlacement.external")
        let card = placement("external", on: screen)
        let start = card.savedFrame
        #expect(start == CGRect(x: -600, y: 340, width: 200, height: 60))
        // The mouse moves diagonally even on a straight edge, where only one axis should change.
        let resized = card.resize(start, from: handle, by: CGVector(dx: 30, dy: 10))
        #expect(resized == expected)
        #expect(placement("external", on: screen).savedFrame.matches(resized))
        _ = card.move(to: screen.origin)
        #expect(placement("external", on: screen).savedFrame.matches(CGRect(origin: screen.origin, size: resized.size)))
        #expect(placement("other", on: screen).savedFrame.size == size)
    }

    @Test func cornerResizeStopsAtTheScreenEdgeAndMinimumReadableSize() {
        let screen = CGRect(x: 50, y: -500, width: 800, height: 500)
        let card = placement("small", on: screen)
        let start = CGRect(x: 150, y: -300, width: 200, height: 60)
        let large = card.resize(start, from: .topRight, by: CGVector(dx: 2000, dy: 2000))
        #expect(large == CGRect(x: 150, y: -300, width: 700, height: 300))
        // Pull past the opposite corner: the card stays upright and its contents stay readable.
        let small = card.resize(large, from: .bottomLeft, by: CGVector(dx: 3000, dy: 3000))
        #expect(small == CGRect(x: 700, y: -45, width: 150, height: 45))
    }

    @Test func aCardMovedWhileItNamedTheBreakShowsAPhraseAtItsNaturalSize() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Dragged a quarter of the way across and halfway up, without a resize.
        #expect(placement("built-in", on: screen).move(to: CGPoint(x: 200, y: 270)) == CGPoint(x: 200, y: 270))

        // Moving leaves the scale at one, so a 500-point phrase's card is its natural size, a quarter of the way across
        // its room.
        #expect(phraseCard(CGSize(width: 500, height: 60), on: screen).savedFrame
            == CGRect(x: 125, y: 270, width: 500, height: 60))
        // So is a shorter phrase's card.
        #expect(phraseCard(CGSize(width: 150, height: 60), on: screen).savedFrame
            == CGRect(x: 212.5, y: 270, width: 150, height: 60))
    }

    @Test func aCardMovedWhileItShowedAPhraseNamesTheBreakAtItsNaturalSize() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let phrase = phraseCard(CGSize(width: 500, height: 60), on: screen)
        #expect(phrase.move(to: CGPoint(x: 125, y: 270)) == CGPoint(x: 125, y: 270))

        // The move saved a scale of one rather than the phrase's 500 points, so the 200 by 60 card is its natural
        // size a quarter of the way across, and so is a shorter phrase's card.
        #expect(placement("built-in", on: screen).savedFrame == CGRect(x: 200, y: 270, width: 200, height: 60))
        #expect(phraseCard(CGSize(width: 150, height: 60), on: screen).savedFrame
            == CGRect(x: 212.5, y: 270, width: 150, height: 60))
    }

    @Test func aCardEnlargedWhileItNamedTheBreakShowsPhrasesAtTheSameScale() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let title = placement("built-in", on: screen)
        // Dragging the top right corner makes the 200 by 60 card twice as big.
        let enlarged = title.resize(title.savedFrame, from: .topRight, by: CGVector(dx: 200, dy: 60))
        #expect(enlarged.size == CGSize(width: 400, height: 120))

        // That saves a scale of two, so a phrase's card is twice its own natural size too. Fitting it into the
        // 400 points the drag left would draw a long phrase smaller than the break's name.
        #expect(phraseCard(CGSize(width: 300, height: 60), on: screen).savedFrame.size == CGSize(width: 600, height: 120))
        #expect(phraseCard(CGSize(width: 150, height: 60), on: screen).savedFrame.size == CGSize(width: 300, height: 120))
    }

    @Test func aResizeOfACardThatShowsAPhraseIsReadBackAsItWasMade() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let phrase = phraseCard(CGSize(width: 300, height: 60), on: screen)
        let resized = phrase.resize(phrase.savedFrame, from: .topRight, by: CGVector(dx: 150, dy: 40))
        #expect(resized == CGRect(x: 350, y: 22, width: 450, height: 100))

        // The next break with a phrase this long gets the frame the drag left.
        #expect(phraseCard(CGSize(width: 300, height: 60), on: screen).savedFrame == resized)
        // The drag saved one and a half times the natural width and five thirds of the natural height, so the 200 by 60
        // card is 300 by 100.
        #expect(placement("built-in", on: screen).savedFrame.size == CGSize(width: 300, height: 100))
        // A card of another natural height scales its height by five thirds too, rather than taking the drag's
        // 100 points.
        #expect(phraseCard(CGSize(width: 200, height: 90), on: screen).savedFrame.size
            == CGSize(width: 300, height: 150))
    }

    @Test func aDisplayWithAnOldBannerSizeStartsAtTheDefaultAndSavesItsNextDrag() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Point sizes from the previous format would fill the display if read as scale factors.
        defaults.set([0.25, 0.5, 300.0, 90.0], forKey: "breakCardPosition.built-in")
        let card = placement("built-in", on: screen)
        #expect(card.savedFrame == CGRect(x: 400, y: 22, width: 200, height: 60))
        #expect(!BreakCardPlacement.canReset(in: defaults))

        _ = card.move(to: CGPoint(x: 100, y: 300))
        #expect(placement("built-in", on: screen).savedFrame == CGRect(x: 100, y: 300, width: 200, height: 60))
        #expect(BreakCardPlacement.canReset(in: defaults))
    }

    @Test func aCardThatShowsAPhraseStaysReadableAndOnTheScreen() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // A scale of three quarters, as far as a card shrinks, makes a 400 by 60 phrase's card 300 by 45.
        defaults.set([0.5, 0.5, 0.75, 0.75], forKey: "breakCardPlacement.built-in")
        #expect(phraseCard(CGSize(width: 400, height: 60), on: screen).savedFrame.size == CGSize(width: 300, height: 45))

        // Three times the natural width. A 400-point phrase's card would be 1200 points wide at that scale, on a
        // screen of 1000.
        defaults.set([0.5, 0.5, 3.0, 1.0], forKey: "breakCardPlacement.built-in")
        #expect(phraseCard(CGSize(width: 400, height: 60), on: screen).savedFrame
            == CGRect(x: 0, y: 270, width: 1000, height: 60))
    }

    @Test func aPhraseCardFittedToTheScreenKeepsItsScaleAndPlaceWhenMoved() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // The 200 by 60 card's right edge dragged as far as it goes: three times its natural width, at the right of
        // the screen.
        let title = placement("built-in", on: screen)
        #expect(title.resize(title.savedFrame, from: .right, by: CGVector(dx: 400, dy: 0))
            == CGRect(x: 400, y: 22, width: 600, height: 60))
        // That scale makes a 400-point phrase's card 1200 wide, fitted to the screen's 1000.
        let phrase = phraseCard(CGSize(width: 400, height: 60), on: screen)
        #expect(phrase.savedFrame == CGRect(x: 0, y: 22, width: 1000, height: 60))

        // Moved straight up, it's where it was dropped.
        #expect(phrase.move(to: CGPoint(x: 0, y: 405)) == CGPoint(x: 0, y: 405))
        #expect(phraseCard(CGSize(width: 400, height: 60), on: screen).savedFrame
            == CGRect(x: 0, y: 405, width: 1000, height: 60))
        // The 1000 points it was fitted to aren't the scale it was dragged to, and filling the screen's width, it
        // had no place across to save. So the 200 by 60 card is still three times its natural width, at the right,
        // and so is a shorter phrase's card.
        #expect(placement("built-in", on: screen).savedFrame == CGRect(x: 400, y: 405, width: 600, height: 60))
        #expect(phraseCard(CGSize(width: 150, height: 60), on: screen).savedFrame
            == CGRect(x: 550, y: 405, width: 450, height: 60))
    }

    @Test func aPhraseCardFittedToTheScreenKeepsItsWidthScaleAndPlaceWhenACornerIsDraggedStraightUp() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Three times the natural width, three quarters of the way across, makes a 400-point phrase's card 1200
        // wide, fitted to the screen's 1000.
        defaults.set([0.75, 0.5, 3.0, 1.0], forKey: "breakCardPlacement.built-in")
        let phrase = phraseCard(CGSize(width: 400, height: 60), on: screen)
        let taller = phrase.resize(phrase.savedFrame, from: .topRight, by: CGVector(dx: 0, dy: 30))
        #expect(taller == CGRect(x: 0, y: 270, width: 1000, height: 90))

        // The drag left the width as it was, so the width keeps its scale rather than the one the screen left it.
        // Filling the screen's width, the card had no place across to save, so the 200 by 60 card stays three
        // quarters of the way across. The drag made the height one and a half times the natural height.
        let title = placement("built-in", on: screen).savedFrame
        #expect(title.minX == 300)
        #expect(title.size == CGSize(width: 600, height: 90))
    }

    @Test func aPhraseCardFittedToTheScreenKeepsItsScaleWhenPushedAgainstTheScreenEdge() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Three times the natural width makes a 400-point phrase's card 1200 wide, fitted to the screen's 1000.
        defaults.set([0.5, 0.5, 3.0, 1.0], forKey: "breakCardPlacement.built-in")
        let phrase = phraseCard(CGSize(width: 400, height: 60), on: screen)
        // The right edge is already at the screen's edge, so the card can't grow.
        let pushed = phrase.resize(phrase.savedFrame, from: .right, by: CGVector(dx: 50, dy: 0))
        #expect(pushed == CGRect(x: 0, y: 270, width: 1000, height: 60))

        // Trying to make it wider didn't make it narrower: the scale is still three times the natural width, so the
        // 200 by 60 card is 600 points wide.
        #expect(placement("built-in", on: screen).savedFrame.size == CGSize(width: 600, height: 60))
    }

    @Test func aPhraseCardTooWideForTheScreenMovedBeforeAnyResizeKeepsTheScaleAtOne() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // A phrase's card that doesn't fit on the screen even at its natural size, 1200 points wide.
        let phrase = phraseCard(CGSize(width: 1200, height: 60), on: screen)
        #expect(phrase.move(to: CGPoint(x: 0, y: 135)) == CGPoint(x: 0, y: 135))

        // Moving preserves the natural scale. With no room to drag horizontally, the card stays centered.
        #expect(placement("built-in", on: screen).savedFrame == CGRect(x: 400, y: 135, width: 200, height: 60))
    }

    @Test func aPhraseCardWithLessThanAPointOfRoomAcrossKeepsItsPlaceWhenMoved() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // 2.49875 times the natural width, at the right of the screen, makes a 400-point phrase's card 999.5 wide,
        // with half a point of room across.
        defaults.set([1.0, 0.5, 2.49875, 1.0], forKey: "breakCardPlacement.built-in")
        let phrase = phraseCard(CGSize(width: 400, height: 60), on: screen)
        #expect(phrase.savedFrame.matches(CGRect(x: 0.5, y: 270, width: 999.5, height: 60)))
        // Moved up, and a quarter point to the left: halfway across its room.
        #expect(phrase.move(to: CGPoint(x: 0.25, y: 405)) == CGPoint(x: 0.25, y: 405))

        // Half a point of room is too little to place a card by, so the place stays at the right. The scale stays
        // too, which makes the 200 by 60 card 499.75 points wide.
        #expect(placement("built-in", on: screen).savedFrame.matches(CGRect(x: 500.25, y: 405,
                                                                           width: 499.75, height: 60)))
    }

    @Test func aCardTallerThanTheScreenKeepsItsHeightAndPlaceWhenMovedAcross() {
        // A card made 900 points high a quarter of the way up a taller screen, on a display now 600 high.
        defaults.set([0.5, 0.25, 1.5, 15.0], forKey: "breakCardPlacement.external")
        let short = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let card = placement("external", on: short)
        #expect(card.savedFrame == CGRect(x: 350, y: 0, width: 300, height: 600))
        #expect(card.move(to: CGPoint(x: 100, y: 0)) == CGPoint(x: 100, y: 0))

        // Moved only across, it had no room to move up or down, nor its full height to save. So once the display
        // is tall enough again, the card has both back, across where it was dropped.
        let tall = CGRect(x: 0, y: 0, width: 1000, height: 1200)
        #expect(placement("external", on: tall).savedFrame == CGRect(x: 100, y: 75, width: 300, height: 900))
    }

    @Test func aDragBackToTheLengthItStartedAtSavesThatLength() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Centered on the screen, away from where a card starts out, so the drag back isn't a reset.
        defaults.set([0.5, 0.5, 1.0, 1.0], forKey: "breakCardPlacement.built-in")
        let card = placement("built-in", on: screen)
        let start = card.savedFrame
        // Every event of a drag resizes the frame the card had when it was grabbed. This drag pulls the right
        // edge out 100 points, then back.
        _ = card.resize(start, from: .right, by: CGVector(dx: 100, dy: 0))
        #expect(placement("built-in", on: screen).savedFrame.width == 300)
        #expect(card.resize(start, from: .right, by: CGVector(dx: 0, dy: 0)).width == 200)

        // The card ends as long as it started, but not as long as the 300 points its saved scale showed a moment ago,
        // so that's a change to save. Saving every length passes this too. It rules out keeping a length that's what
        // the drag started from, rather than what the saved placement shows.
        #expect(placement("built-in", on: screen).savedFrame.width == 200)
    }

    @Test func aPhraseCardDraggedBackToItsDefaultPlaceLeavesNothingToReset() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Move the banner while it shows a short title, then move it back while it shows a wider phrase.
        _ = placement("built-in", on: screen).move(to: CGPoint(x: 100, y: 300))
        #expect(BreakCardPlacement.canReset(in: defaults))

        let phrase = phraseCard(CGSize(width: 230, height: 60), on: screen)
        #expect(phrase.move(to: CGPoint(x: 385, y: 22)) == CGPoint(x: 385, y: 22))
        #expect(!BreakCardPlacement.canReset(in: defaults))
        #expect(phrase.savedFrame == CGRect(x: 385, y: 22, width: 230, height: 60))
    }

    @Test func theSnoozeMenuOpensBelowItsButtonWhereTheDisplayHasRoom() {
        // The display's visible part starts 40 points up, above a Dock.
        let card = placement("built-in", on: CGRect(x: 0, y: 40, width: 1000, height: 660))
        let button = CGRect(x: 400, y: 340, width: 158, height: 34)
        // A gap of 6 points below the button, which is where the menu's top goes.
        #expect(card.menuTop(by: button, menuHeight: 154) == 334)
    }

    @Test func theSnoozeMenuOpensAboveItsButtonAtTheBottomOfTheDisplay() {
        let card = placement("built-in", on: CGRect(x: 0, y: 40, width: 1000, height: 660))
        // Where a card starts out: 22 points up the visible display, with its buttons 12 points up the card.
        let button = CGRect(x: 400, y: 74, width: 158, height: 34)
        // Below, the menu would end 86 points under the screen. Above, its bottom is 6 points over the button's
        // top at 108, so its own top is 154 points higher.
        #expect(card.menuTop(by: button, menuHeight: 154) == 268)
    }

    @Test func theSnoozeMenuOpensBelowItsButtonWhenItFitsToThePoint() {
        let card = placement("built-in", on: CGRect(x: 0, y: 40, width: 1000, height: 660))
        // 200 less the gap of 6 and the menu's 154 is the display's 40 exactly.
        #expect(card.menuTop(by: CGRect(x: 400, y: 200, width: 158, height: 34), menuHeight: 154) == 194)
        // A point lower, the menu would end under the visible display, so it goes above the button.
        #expect(card.menuTop(by: CGRect(x: 400, y: 199, width: 158, height: 34), menuHeight: 154) == 393)
    }
}
