import BradipoCore
import CoreGraphics
import Foundation
import Testing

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

    /// A card that says a phrase, where the card that names the break is the 200 by 60 one above.
    private func phraseCard(_ cardSize: CGSize, on screen: CGRect) -> BreakCardPlacement {
        BreakCardPlacement(displayID: "built-in", visibleFrame: screen, cardSize: cardSize, titleCardSize: size,
                           defaults: defaults)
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
        defaults.set([1.0, 1.0, 400.0, 150.0], forKey: "breakCardPosition.external")
        defaults.set(900, forKey: "workSeconds")
        #expect(BreakCardPlacement.canReset(in: defaults, visibleFrames: ["built-in": screen]) { size })
        _ = card.move(to: CGPoint(x: 10, y: 100))
        _ = card.resize(card.savedFrame, from: .topRight, by: CGVector(dx: 200, dy: 90))

        BreakCardPlacement.resetAll(in: defaults)
        let reconnected = placement("external", on: screen)
        let original = CGRect(x: 400, y: 22, width: 200, height: 60)
        #expect(card.savedFrame == original)
        #expect(reconnected.savedFrame == original)
        #expect(!BreakCardPlacement.canReset(in: defaults, visibleFrames: ["built-in": screen]) { size })
        #expect(defaults.dictionaryRepresentation()["workSeconds"] as? Int == 900)
    }

    @Test func resetIsAvailableOnlyWhilePositionOrSizeDiffers() {
        let screen = CGRect(x: -815, y: 13, width: 815, height: 641)
        let card = placement("external", on: screen)
        let original = card.savedFrame
        func canReset() -> Bool {
            BreakCardPlacement.canReset(in: defaults, visibleFrames: ["external": screen]) { size }
        }
        #expect(!canReset())

        // Older builds could persist the default frame as normalized coordinates.
        defaults.set([(original.minX - screen.minX) / (screen.width - size.width),
                      (original.minY - screen.minY) / (screen.height - size.height),
                      size.width, size.height], forKey: "breakCardPosition.external")
        #expect(!canReset())
        _ = card.move(to: original.offsetBy(dx: 0.5, dy: 0).origin)
        #expect(canReset())
        _ = card.move(to: original.origin)
        #expect(!canReset())

        _ = card.resize(original, from: .top, by: CGVector(dx: 0, dy: 10))
        #expect(canReset())
        _ = card.resize(card.savedFrame, from: .top, by: CGVector(dx: 0, dy: -10))
        #expect(!canReset())
        // Returning to the default by hand should also clear it for a later disconnect.
        #expect(!BreakCardPlacement.canReset(in: defaults, visibleFrames: [:]) { size })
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
        defaults.set([0.5, 0.5, 200.0, 60.0], forKey: "breakCardPosition.external")
        let card = placement("external", on: screen)
        let start = card.savedFrame
        #expect(start == CGRect(x: -600, y: 340, width: 200, height: 60))
        // The mouse moves diagonally even on a straight edge, where only one axis should change.
        let resized = card.resize(start, from: handle, by: CGVector(dx: 30, dy: 10))
        #expect(resized == expected)
        #expect(placement("external", on: screen).savedFrame == resized)
        _ = card.move(to: screen.origin)
        #expect(placement("external", on: screen).savedFrame == CGRect(origin: screen.origin, size: resized.size))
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

        // The move saved the title card's width. A phrase's card isn't squeezed into those 200 points, and
        // it's as far across the room it has to move in as the title card was.
        #expect(phraseCard(CGSize(width: 500, height: 60), on: screen).savedFrame
            == CGRect(x: 125, y: 270, width: 500, height: 60))
        // Nor does a shorter phrase float in them.
        #expect(phraseCard(CGSize(width: 150, height: 60), on: screen).savedFrame
            == CGRect(x: 212.5, y: 270, width: 150, height: 60))
    }

    @Test func aCardMovedWhileItShowedAPhraseNamesTheBreakAtItsNaturalSize() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        let phrase = phraseCard(CGSize(width: 500, height: 60), on: screen)
        #expect(phrase.move(to: CGPoint(x: 125, y: 270)) == CGPoint(x: 125, y: 270))

        // The phrase's 500 points of width weren't what was saved, so the title card doesn't float in them.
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

        // A phrase's card is twice its own size then, rather than fitted into the title card's 400 points,
        // which would draw a long phrase smaller than the break's name.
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
        // What's saved is that size for the title card: one and a half times its 200 points across, as the
        // phrase's card is one and a half times its 300, and 100 points high.
        #expect(placement("built-in", on: screen).savedFrame.size == CGSize(width: 300, height: 100))
    }

    @Test func aPlacementSavedBeforeCardsShowedPhrasesReadsAsItDid() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // Earlier versions saved the size of the card, which always named the break.
        defaults.set([0.25, 0.5, 300.0, 90.0], forKey: "breakCardPosition.built-in")
        let asBefore = CGRect(x: 175, y: 255, width: 300, height: 90)
        #expect(placement("built-in", on: screen).savedFrame == asBefore)
        // The app now measures the title card for every break. Without a phrase, it's the card itself.
        #expect(phraseCard(size, on: screen).savedFrame == asBefore)
        // That card was one and a half times its natural size, so a phrase's card is too.
        #expect(phraseCard(CGSize(width: 400, height: 60), on: screen).savedFrame.size == CGSize(width: 600, height: 90))
    }

    @Test func aCardThatShowsAPhraseStaysReadableAndOnTheScreen() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        // The title card shrunk as far as it goes, to three quarters of its size.
        defaults.set([0.5, 0.5, 150.0, 45.0], forKey: "breakCardPosition.built-in")
        #expect(phraseCard(CGSize(width: 400, height: 60), on: screen).savedFrame.size == CGSize(width: 300, height: 45))

        // The title card three times as wide. A phrase's card would be 1200 points wide at that scale, on a
        // screen of 1000.
        defaults.set([0.5, 0.5, 600.0, 60.0], forKey: "breakCardPosition.built-in")
        #expect(phraseCard(CGSize(width: 400, height: 60), on: screen).savedFrame
            == CGRect(x: 0, y: 270, width: 1000, height: 60))
    }

    @Test func aPhraseCardDraggedBackToItsDefaultPlaceLeavesNothingToReset() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 600)
        func canReset() -> Bool {
            BreakCardPlacement.canReset(in: defaults, visibleFrames: ["built-in": screen]) { size }
        }
        // Moved while it named the break, which saved the title card's 200 points of width.
        _ = placement("built-in", on: screen).move(to: CGPoint(x: 100, y: 300))
        #expect(canReset())

        // 200 points don't scale to a width of 230 exactly, so this card reads a width a rounding error off
        // its own. Dragged back to where a card starts out, it's the default card all the same.
        let phrase = phraseCard(CGSize(width: 230, height: 60), on: screen)
        #expect(phrase.move(to: CGPoint(x: 385, y: 22)) == CGPoint(x: 385, y: 22))
        #expect(!canReset())
        #expect(phrase.savedFrame == CGRect(x: 385, y: 22, width: 230, height: 60))
    }
}
