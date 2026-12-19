import BradipoCore
import Foundation
import Testing

@Test func eachLineIsAPhrase() {
    #expect(BreakPhrases.list("Look out of the window\nHave a walk", default: "Short break")
        == ["Look out of the window", "Have a walk"])
    // Only a line break ends a phrase, so one can have a comma in it.
    #expect(BreakPhrases.list("Stand up, then stretch", default: "Short break") == ["Stand up, then stretch"])
}

@Test func theDefaultIsTheOnlyPhraseWithoutAny() {
    #expect(BreakPhrases.list(nil, default: "Short break") == ["Short break"])
    // A list with every phrase deleted is saved as empty text.
    #expect(BreakPhrases.list("", default: "Short break") == ["Short break"])
}

@Test func linesWithoutAPhraseFallBackToTheDefault() {
    // Deleting every phrase can leave line breaks, spaces and tabs behind, which would show a blank banner.
    #expect(BreakPhrases.list("\n  \n\t\n", default: "Long break") == ["Long break"])
}

@Test func onlyTextWithAPhraseHasOne() {
    // Settings shows the default in grey while the list has no phrase, as that's when the banner says it.
    #expect(!BreakPhrases.hasPhrase(""))
    #expect(!BreakPhrases.hasPhrase("\n  \n\t\r\n"))
    #expect(BreakPhrases.hasPhrase("\n  Have a walk\n"))
}

@Test(arguments: ["\u{00a0}\u{200b}\r\n\u{2028}\u{3000}", " \u{301}", "\u{200d}", "🌿",
                  String(repeating: " \r\n", count: 100) + "Stretch"])
func theEditorsPlaceholderAgreesWithTheBannersFallback(text: String) {
    #expect(BreakPhrases.hasPhrase(text) == (BreakPhrases.list(text, default: "Fallback") != ["Fallback"]))
}

@Test func blankLinesBetweenPhrasesAreLeftOut() {
    // Otherwise every blank line would be a break with nothing in the banner.
    #expect(BreakPhrases.list("\nHave a walk\n\n   \nStretch\n", default: "Short break") == ["Have a walk", "Stretch"])
}

@Test func spacesAroundAPhraseAreTrimmed() {
    // The banner's padding is around the words, so spaces typed before or after them would put them off center.
    #expect(BreakPhrases.list("  Have a walk \t", default: "Short break") == ["Have a walk"])
    // The spaces between the words are the phrase's own.
    #expect(BreakPhrases.list("Have   a walk", default: "Short break") == ["Have   a walk"])
}

@Test func pastedLineEndingsSeparatePhrases() {
    // Text copied on Windows ends its lines with a return and a line feed, which mustn't leave the return in a
    // phrase or count as a blank line between two.
    #expect(BreakPhrases.list("Have a walk\r\nStretch", default: "Short break") == ["Have a walk", "Stretch"])
}

private extension BreakPhrases {
    /// The phrase of a break whose banner shows it.
    mutating func next(for kind: BreakKind, saved: String?, default fallback: String) -> String {
        let phrase = pick(for: kind, saved: saved, default: fallback)
        markShown(phrase, for: kind)
        return phrase
    }
}

@Test func twoPhrasesTakeTurns() {
    var phrases = BreakPhrases()
    // Either of two phrases can come first, so a list of one says which the last break showed.
    #expect(phrases.next(for: .short, saved: "Stretch", default: "Short break") == "Stretch")
    // From then on, the only phrase that isn't a repeat is the other one.
    let two = "Stretch\nHave a walk"
    #expect(phrases.next(for: .short, saved: two, default: "Short break") == "Have a walk")
    #expect(phrases.next(for: .short, saved: two, default: "Short break") == "Stretch")
    #expect(phrases.next(for: .short, saved: two, default: "Short break") == "Have a walk")
}

@Test func threePhrasesNeverRepeatAndAllTurnUp() {
    var phrases = BreakPhrases()
    let saved = "Stretch\nHave a walk\nMake some tea"
    var shown: [String] = []
    for _ in 0..<200 {
        shown.append(phrases.next(for: .short, saved: saved, default: "Short break"))
    }
    // The pick is random, so only what can't happen is certain: a phrase from outside the list, and the
    // same phrase for two breaks in a row.
    #expect(shown.allSatisfy { ["Stretch", "Have a walk", "Make some tea"].contains($0) })
    #expect(zip(shown, shown.dropFirst()).allSatisfy { $0 != $1 })
    // Each break picks between two phrases, so one that never turned up in 200 breaks was never going to.
    // A pick that always took the first phrase it could would swap the first two forever.
    #expect(Set(shown) == ["Stretch", "Have a walk", "Make some tea"])
}

@Test func theOnlyPhraseRepeats() {
    var phrases = BreakPhrases()
    // There's no other phrase to pick, and the banner mustn't be blank for want of one.
    #expect(phrases.next(for: .short, saved: "Stretch", default: "Short break") == "Stretch")
    #expect(phrases.next(for: .short, saved: "Stretch", default: "Short break") == "Stretch")
    // The same phrase on every line is one phrase as well.
    #expect(phrases.next(for: .short, saved: "Stretch\nStretch", default: "Short break") == "Stretch")
    #expect(phrases.next(for: .short, saved: "Stretch\nStretch", default: "Short break") == "Stretch")
}

@Test func shortAndLongBreaksRememberTheirLastPhraseApart() {
    var phrases = BreakPhrases()
    // Both kinds have the same two phrases, and both showed "Stretch" last.
    #expect(phrases.next(for: .short, saved: "Stretch", default: "Short break") == "Stretch")
    #expect(phrases.next(for: .long, saved: "Stretch", default: "Long break") == "Stretch")
    let two = "Stretch\nHave a walk"
    #expect(phrases.next(for: .short, saved: two, default: "Short break") == "Have a walk")
    // If the kinds shared what was shown last, the short break's "Have a walk" would turn this into "Stretch",
    // the phrase the long break before it showed.
    #expect(phrases.next(for: .long, saved: two, default: "Long break") == "Have a walk")
    #expect(phrases.next(for: .short, saved: two, default: "Short break") == "Stretch")
    #expect(phrases.next(for: .long, saved: two, default: "Long break") == "Stretch")
}

@Test func aBreakWithoutTheBannerDoesntTakeATurn() {
    var phrases = BreakPhrases()
    let two = "Stand up\nGet a glass of water"
    let shown = phrases.next(for: .long, saved: two, default: "Long break")
    // With the banner turned off, this break picks the other phrase, which nobody sees.
    #expect(phrases.pick(for: .long, saved: two, default: "Long break") != shown)
    // So the next banner still takes turns with the last one, instead of showing its phrase again.
    #expect(phrases.next(for: .long, saved: two, default: "Long break") != shown)
}

@Test func aBannerTurnedOnDuringABreakTakesTheTurnOnce() {
    var phrases = BreakPhrases()
    let two = "Stand up\nGet a glass of water"
    // The banner is off as the break starts, and turned on, off and on again during it.
    let phrase = phrases.pick(for: .long, saved: two, default: "Long break")
    phrases.markShown(phrase, for: .long)
    phrases.markShown(phrase, for: .long)
    #expect(phrases.next(for: .long, saved: two, default: "Long break") != phrase)
}

@Test func everyBreakSaysTheDefaultWithoutPhrases() {
    var phrases = BreakPhrases()
    #expect(phrases.next(for: .short, saved: nil, default: "Short break") == "Short break")
    #expect(phrases.next(for: .short, saved: "", default: "Short break") == "Short break")
    #expect(phrases.next(for: .short, saved: " \n", default: "Short break") == "Short break")
    #expect(phrases.next(for: .long, saved: nil, default: "Long break") == "Long break")
}

@Test func aListEditedBetweenBreaksIsWhatTheNextBreakPicksFrom() {
    var phrases = BreakPhrases()
    #expect(phrases.next(for: .short, saved: "Stretch", default: "Short break") == "Stretch")
    // The phrase shown last is gone from the list, and neither new one is a repeat of it.
    let edited = phrases.next(for: .short, saved: "Have a walk\nMake some tea", default: "Short break")
    #expect(["Have a walk", "Make some tea"].contains(edited))
    // With every phrase deleted, the next break is back to the default.
    #expect(phrases.next(for: .short, saved: "", default: "Short break") == "Short break")
}

@Test(arguments: [BreakKind.short, .long]) func theInitialTextReadsAsPhrasesTypedOnePerLine(kind: BreakKind) {
    let text = BreakPhrases.initialText(for: kind)
    // The editor shows the text as it is, so it should look as if the phrases had been typed there: each line is
    // one of them, with no blank line or spaces around it to tidy up, and no line break after the last, which
    // would leave an empty line below it.
    #expect(BreakPhrases.list(text, default: kind.title()).joined(separator: "\n") == text)
}

/// The English phrases that a kind of break picks from until its list is edited.
private func initialPhrases(for kind: BreakKind) -> [String] {
    let english = Locale(identifier: "en")
    return BreakPhrases.list(BreakPhrases.initialText(for: kind, in: english), default: kind.title(in: english))
}

@Test(arguments: [BreakKind.short, .long]) func everyInitialPhraseFitsOneBannerLine(kind: BreakKind) {
    // A line of the banner takes about 60 letters of English, and an idea for a break should read at a glance,
    // without going on to a second line.
    #expect(initialPhrases(for: kind).filter { $0.count > 60 } == [])
}

@Test(arguments: [BreakKind.short, .long]) func noInitialPhraseIsListedTwice(kind: BreakKind) {
    // The banner would show that idea twice as often as the rest. The same words with other capitals are the
    // same idea.
    let phrases = initialPhrases(for: kind).map { $0.lowercased() }
    #expect(Set(phrases).count == phrases.count)
}

@Test func theReadmesExamplesAreInitialPhrasesForTheirKindOfBreak() {
    // The README names these as phrases the lists start with, so rewording or swapping the lists would
    // contradict it.
    #expect(initialPhrases(for: .short).contains("Look into the distance and blink slowly"))
    #expect(!initialPhrases(for: .long).contains("Look into the distance and blink slowly"))
    #expect(initialPhrases(for: .long).contains("Take an easy walk away from your desk"))
    #expect(!initialPhrases(for: .short).contains("Take an easy walk away from your desk"))
}

@Test(arguments: [BreakKind.short, .long]) func theItalianIdeasAreAsManyAndFitTheBannerToo(kind: BreakKind) {
    // An Italian reader whose lists have never been edited gets these instead of the English ones.
    let italian = Locale(identifier: "it_IT")
    let text = BreakPhrases.initialText(for: kind, in: italian)
    let phrases = BreakPhrases.list(text, default: kind.title(in: italian))
    #expect(phrases.joined(separator: "\n") == text)
    #expect(phrases.count == initialPhrases(for: kind).count)
    #expect(phrases.filter { $0.count > 60 } == [])
    #expect(Set(phrases.map { $0.lowercased() }).count == phrases.count)
    #expect(Set(phrases).isDisjoint(with: initialPhrases(for: kind)))
}

@Test func theItalianIdeasStartWithTheReadmesExamples() {
    let italian = Locale(identifier: "it_IT")
    #expect(BreakPhrases.initialText(for: .short, in: italian).split(separator: "\n")
        .contains("Guarda lontano e sbatti lentamente le palpebre"))
    #expect(BreakPhrases.initialText(for: .long, in: italian).split(separator: "\n")
        .contains("Allontanati dalla scrivania per una passeggiata"))
}
