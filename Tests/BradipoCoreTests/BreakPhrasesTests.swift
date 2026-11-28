import BradipoCore
import Testing

@Test func eachLineIsAPhrase() {
    #expect(BreakPhrases.list("Look out of the window\nHave a walk", default: "Short break")
        == ["Look out of the window", "Have a walk"])
    // Only a line break ends a phrase, so one can have a comma in it.
    #expect(BreakPhrases.list("Stand up, then stretch", default: "Short break") == ["Stand up, then stretch"])
}

@Test func theDefaultIsTheOnlyPhraseUntilOneIsTyped() {
    #expect(BreakPhrases.list(nil, default: "Short break") == ["Short break"])
    // Settings reads text that was never saved as empty.
    #expect(BreakPhrases.list("", default: "Short break") == ["Short break"])
}

@Test func linesWithoutAPhraseFallBackToTheDefault() {
    // Deleting every phrase can leave line breaks, spaces and tabs behind, which would show a blank banner.
    #expect(BreakPhrases.list("\n  \n\t\n", default: "Long break") == ["Long break"])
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
