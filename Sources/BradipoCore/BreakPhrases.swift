import Foundation

/// What the break banner says. Settings keeps a list of phrases for each kind of break, and each break shows one
/// of its kind's phrases, picked at random.
public struct BreakPhrases: Sendable {
    /// The phrase that the last break of each kind showed, which the next one of that kind doesn't pick again.
    private var last: [BreakKind: String] = [:]

    public init() {}

    /// The phrases in the text that Settings saves, which has one on each line. A phrase loses the spaces around
    /// it, and a blank line isn't one. Without any, the default is the only phrase, so the banner is never blank.
    /// - Parameter saved: Nil while nothing is saved or registered for the list, and empty once every phrase is
    ///   deleted from it.
    public static func list(_ saved: String?, default fallback: String) -> [String] {
        let phrases = (saved ?? "").split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return phrases.isEmpty ? [fallback] : phrases
    }

    /// The text that a kind of break's list holds until something else is saved: a few ideas, one on each line as
    /// if they'd been typed, so the banner says more than which kind of break it is without anyone having to think
    /// of phrases first. A short break has time for something at the desk, and a long one for getting away from it.
    /// None of them says how long to do it for, since breaks can be set to any length.
    public static func initialText(for kind: BreakKind) -> String {
        let phrases = switch kind {
        case .short:
            ["Look at something far away", "Close your eyes", "Blink slowly a few times",
             "Take a few deep breaths", "Roll your shoulders", "Stretch your arms above your head",
             "Unclench your jaw", "Sit up straight"]
        case .long:
            ["Stand up and walk around", "Stretch your back and legs", "Get a glass of water",
             "Make yourself a cup of tea", "Step outside for some air", "Look out of the window"]
        }
        return phrases.joined(separator: "\n")
    }

    /// The phrase for a break that's starting: any of its kind's phrases but the one that the last break of that
    /// kind showed, so none comes twice in a row and two take turns. If there's no other phrase, it's the first.
    /// The text is read each time, so the phrases can change between breaks.
    public mutating func next(for kind: BreakKind, saved: String?, default fallback: String) -> String {
        let phrases = Self.list(saved, default: fallback)
        let phrase = phrases.filter { $0 != last[kind] }.randomElement() ?? phrases[0]
        last[kind] = phrase
        return phrase
    }
}
