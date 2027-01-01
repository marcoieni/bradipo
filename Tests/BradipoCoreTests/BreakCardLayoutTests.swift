import BradipoCore
import CoreGraphics
import Testing

/// What a banner measures at its natural size, where the sloth, the time and the space around them take 151 points
/// beside the phrase or the buttons, whichever is wider.
private func parts(phrase: CGFloat, shown: CGFloat? = nil, whole: CGFloat? = nil, buttons: CGFloat = 330)
    -> BreakCardLayout.Parts {
    let shown = shown ?? phrase
    return BreakCardLayout.Parts(card: CGSize(width: 151 + max(shown, buttons), height: 58),
                                 phraseLine: CGSize(width: phrase, height: 19), phraseWidth: shown,
                                 wholePhraseWidth: whole ?? shown, buttons: CGSize(width: buttons, height: 34))
}

/// "Look into the distance and blink slowly", with buttons a little wider than it: a banner 481 points wide.
private let blink = parts(phrase: 286)
/// One word, such as "Rest".
private let rest = parts(phrase: 34)
/// "Bougez les bras et les jambes au rythme d’une chanson que vous aimez", a little too long for one line.
private let chanson = parts(phrase: 529, shown: 441)
/// A phrase that fills two lines: a banner 611 points wide.
private let twoLines = parts(phrase: 880, shown: 460)
/// One that two lines cut off, and would show in full if they were 620 points wide.
private let cutOff = parts(phrase: 1200, shown: 478, whole: 620)
/// The widest buttons of any language, Malayalam's.
private let wideButtons = parts(phrase: 340, buttons: 505)
private let all = [blink, rest, chanson, twoLines, cutOff, wideButtons]

/// The layout of a banner stretched to these multiples of its natural size.
private func layout(_ parts: BreakCardLayout.Parts, _ width: CGFloat, _ height: CGFloat) -> BreakCardLayout? {
    BreakCardLayout(of: parts, in: CGSize(width: parts.card.width * width, height: parts.card.height * height))
}

@Test(arguments: all)
func aBannerOfItsDefaultSizeOrSmallerHasRoomForThePhraseOrTheButtons(parts: BreakCardLayout.Parts) {
    #expect(layout(parts, 1, 1) == nil)
    #expect(layout(parts, 0.75, 0.75) == nil)
    // Made longer one way and shorter the other, a banner draws its text smaller than at its default size.
    #expect(layout(parts, 3, 0.9) == nil)
    #expect(layout(parts, 0.9, 3) == nil)
}

@Test func aBannerMadeWiderPutsTheButtonsBesideThePhrase() throws {
    // 151 points for the sloth and the time, 286 for the phrase, 12 of space, and 330 for the buttons.
    #expect(BreakCardLayout(of: blink, in: CGSize(width: 778, height: 58)) == nil)
    let layout = try #require(BreakCardLayout(of: blink, in: CGSize(width: 779, height: 58)))
    #expect(layout.place == .besidePhrase)
    #expect(layout.phraseScale == 1)
    #expect(layout.buttonScale == 1)
    #expect(layout.buttonsWidth == 330)
    #expect(layout.width == 779)
    // Wider still, they stay together in the middle, as large as the banner's height allows.
    let wider = try #require(BreakCardLayout(of: blink, in: CGSize(width: 1200, height: 58)))
    #expect(wider == layout)
}

@Test func aBannerMadeTallerPutsTheButtonsBelowThePhrase() throws {
    // 19 points for the phrase, 34 for the buttons, and 18 of space.
    #expect(BreakCardLayout(of: blink, in: CGSize(width: 481, height: 70)) == nil)
    let layout = try #require(BreakCardLayout(of: blink, in: CGSize(width: 481, height: 71)))
    #expect(layout.place == .belowPhrase)
    #expect(layout.scale == 1)
    #expect(layout.phraseScale == 1)
    #expect(layout.buttonScale == 1)
    #expect(layout.buttonsWidth == nil)
    #expect(layout.width == 481)
    // Taller still, they stay as large as the banner's width allows.
    #expect(BreakCardLayout(of: blink, in: CGSize(width: 481, height: 300)) == layout)
}

@Test func aBannerEnlargedByACornerKeepsThePhraseLarge() throws {
    #expect(layout(blink, 1.2, 1.2) == nil)
    // As the buttons come in, the phrase gives up less than a fifth of its size, and has it back soon after.
    let first = try #require(layout(blink, 1.23, 1.23))
    #expect(first.place == .belowPhrase)
    #expect(first.phraseScale >= 1.23 * 0.8)
    #expect(first.buttonScale == 1)
    for scale: CGFloat in [1.5, 2, 3] {
        let larger = try #require(layout(blink, scale, scale))
        #expect(larger.phraseScale == scale)
        #expect(larger.buttonScale > scale * 0.7)
        #expect(larger.scale == scale)
    }
}

@Test func theButtonsGoWhereTheyAreLarger() throws {
    // Three times as wide and half as tall again, a banner has more room beside the phrase than below it.
    #expect(try #require(layout(blink, 3, 1.5)).place == .besidePhrase)
    #expect(try #require(layout(blink, 1.6, 1.6)).place == .belowPhrase)
    // A banner with a single word is as wide as its buttons need, so it has room beside the word in every shape.
    #expect(try #require(layout(rest, 1.5, 1.5)).place == .besidePhrase)
}

@Test func aPhraseOfTwoLinesKeepsThemBesideTheButtons() throws {
    // 151 + 460 + 12 + 330.
    #expect(BreakCardLayout(of: twoLines, in: CGSize(width: 952, height: 58)) == nil)
    let layout = try #require(BreakCardLayout(of: twoLines, in: CGSize(width: 953, height: 58)))
    #expect(layout.place == .besidePhrase)
    // The phrase has all that the buttons leave, which isn't enough for one line.
    #expect(layout.width == 953)
    // With room for it, the phrase goes on one line.
    let wide = try #require(BreakCardLayout(of: twoLines, in: CGSize(width: 1400, height: 58)))
    // 151 + 880 + 12 + 330.
    #expect(wide.width == 1373)
}

@Test func aPhraseThatIsCutOffGetsTheRoomToShowInFullBeforeTheButtonsComeBesideIt() {
    // The stretched banner shows more of the phrase without the buttons, which mustn't cut it off again.
    #expect(BreakCardLayout(of: cutOff, in: CGSize(width: 151 + 478 + 12 + 330, height: 58)) == nil)
    #expect(BreakCardLayout(of: cutOff, in: CGSize(width: 151 + 620 + 12 + 330, height: 58)) != nil)
}

@Test func aPhraseOfTwoLinesMakesRoomForTheButtonsBelowIt() throws {
    // Made taller, the banner keeps the phrase as it is: 38 points for its lines, 34 for the buttons, and 18 of space.
    #expect(BreakCardLayout(of: twoLines, in: CGSize(width: 611, height: 89)) == nil)
    let tall = try #require(BreakCardLayout(of: twoLines, in: CGSize(width: 611, height: 90)))
    #expect(tall.place == .belowPhrase)
    #expect(tall.phraseScale == 1)
    // Enlarged by a corner, two lines would have to give up more than a fifth of their size at first.
    #expect(layout(twoLines, 1.8, 1.8) == nil)
    let large = try #require(layout(twoLines, 1.9, 1.9))
    #expect(large.phraseScale >= 1.9 * 0.8)
}

@Test func aPhraseALittleTooLongForOneLineGoesOnOneAboveTheButtons() throws {
    // At nine tenths of its size rather than on two lines, it leaves the buttons as much room as a shorter one does.
    let layout = try #require(layout(chanson, 1.4, 1.4))
    #expect(layout.place == .belowPhrase)
    #expect(layout.phraseScale > 1.4 * 0.8)
    #expect(529 * layout.phraseScale <= layout.width - 151 * layout.scale)
}

/// From the smallest banner to one four times its natural size, a twentieth of that size at a time.
private let multiples = stride(from: 0.75, through: 4, by: 0.05).map { CGFloat($0) }

@Test(arguments: all)
func thePhraseAndTheButtonsFitNoSmallerThanAtTheDefaultSize(parts: BreakCardLayout.Parts) {
    for width in multiples {
        for height in multiples {
            guard let layout = layout(parts, width, height) else { continue }
            let size = CGSize(width: parts.card.width * width, height: parts.card.height * height)
            #expect(layout.buttonScale >= 1)
            #expect(layout.phraseScale >= layout.buttonScale)
            // The phrase gives up at most a fifth of the size it has alone.
            #expect(layout.phraseScale >= min(width, height) * 0.8)
            #expect(layout.width <= size.width)
            // The phrase takes a second line if what the rest leaves of the width is too narrow for one, by more than a
            // rounding error.
            let besidePhrase = layout.buttonsWidth.map { $0 + layout.spacing } ?? 0
            let room = layout.width - 151 * layout.scale - besidePhrase
            let lines: CGFloat = parts.phraseLine.width * layout.phraseScale > room + 0.001 ? 2 : 1
            let phraseHeight = lines * 19 * layout.phraseScale
            let buttonsHeight = 34 * layout.buttonScale
            switch layout.place {
            case .besidePhrase: #expect(max(phraseHeight, buttonsHeight) < size.height)
            case .belowPhrase: #expect(phraseHeight + layout.spacing + buttonsHeight < size.height)
            }
        }
    }
}

/// Each of these takes two lines that are narrower than the buttons. The first fits on one that's exactly a fifth
/// smaller, and the second doesn't.
private let almostOneLine = parts(phrase: 437.5, shown: 325, buttons: 350)
private let tooLongForOneLine = parts(phrase: 527, shown: 325)

/// The places that the buttons of a banner go through as it's resized through `sizes`, each as they get there.
private func places(_ parts: BreakCardLayout.Parts, _ sizes: [CGSize]) -> [BreakCardLayout.Place] {
    sizes.compactMap { BreakCardLayout(of: parts, in: $0)?.place }.reduce(into: []) { places, place in
        if places.last != place { places.append(place) }
    }
}

@Test(arguments: all + [almostOneLine, tooLongForOneLine])
func aBannerResizedAPointAtATimeNeverGoesBackToAPlace(parts: BreakCardLayout.Parts) {
    for height in [58, 64, 72, 80, 93, 100, 116, 174] as [CGFloat] {
        let wider = places(parts, (360...2400).map { CGSize(width: CGFloat($0), height: height) })
        #expect(wider.count == Set(wider).count, "\(height) points tall, made wider: \(wider)")
    }
    for width in [481, 620, 779, 800, 960, 1100, 1400, 2000] as [CGFloat] {
        let taller = places(parts, (44...400).map { CGSize(width: width, height: CGFloat($0)) })
        #expect(taller.count == Set(taller).count, "\(width) points wide, made taller: \(taller)")
    }
}

@Test func aPhraseThatFitsOnOneLineAFifthSmallerKeepsItsButtonsAsTheBannerIsMadeWider() {
    // The phrase has exactly the least of its size that it may for a while, where rounding could cost it the buttons.
    for width in 630...1000 {
        let layout = BreakCardLayout(of: almostOneLine, in: CGSize(width: CGFloat(width), height: 80))
        #expect(layout?.place == .belowPhrase, "\(width) points wide")
    }
}

// A phrase of two lines is left out: below it, the buttons need a banner so tall that the phrase would first lose more
// than a fifth of its size.
@Test(arguments: [blink, rest, wideButtons])
func aBannerMadeLargerNeverLosesItsButtons(parts: BreakCardLayout.Parts) {
    for width in multiples {
        for height in multiples where layout(parts, width, height) != nil {
            #expect(layout(parts, width + 0.05, height) != nil, "wider than \(width) × \(height)")
            #expect(layout(parts, width, height + 0.05) != nil, "taller than \(width) × \(height)")
        }
    }
}
