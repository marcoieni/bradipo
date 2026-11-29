import Foundation

/// What the break banner says. Settings keeps a list of phrases for each kind of break, and each break shows one
/// of its kind's phrases, picked at random.
public struct BreakPhrases: Sendable {
    /// The phrase that the last break of each kind showed, which the next one of that kind doesn't pick again.
    private var last: [BreakKind: String] = [:]

    public init() {}

    /// The phrases in the text that Settings saves, which has one on each line. A phrase loses the spaces around
    /// it, and a blank line isn't one. Without any, the default is the only phrase, so the banner is never blank.
    /// - Parameter saved: Nil or empty until phrases are typed.
    public static func list(_ saved: String?, default fallback: String) -> [String] {
        let phrases = Self.phrases(in: saved ?? "")
        return phrases.isEmpty ? [fallback] : phrases
    }

    /// Ideas for a kind of break's phrases, which Settings can add to its list so it needn't start from nothing.
    /// A short break has time for something at the desk, and a long one for getting away from it. None of them
    /// says how long to do it for, since breaks can be set to any length.
    public static func suggestions(for kind: BreakKind) -> [String] {
        switch kind {
        case .short:
            ["Look at something far away", "Close your eyes for a moment", "Blink slowly a few times",
             "Take a few deep breaths", "Roll your shoulders", "Stretch your arms above your head",
             "Unclench your jaw", "Sit up straight"]
        case .long:
            ["Stand up and walk around", "Stretch your back and legs", "Get a glass of water",
             "Make yourself a cup of tea", "Step outside for some air", "Look out of the window"]
        }
    }

    /// The suggestions that aren't among the saved text's phrases yet. A phrase typed with other capitals is the
    /// same idea, and adding it again would only have the banner show it twice as often.
    public static func missing(_ suggestions: [String], in saved: String) -> [String] {
        let present = Set(phrases(in: saved).map { $0.lowercased() })
        return suggestions.filter { !present.contains($0.lowercased()) }
    }

    /// The saved text with the suggestions it's missing after it, one on each line, as if they'd been typed there.
    /// The text before them is the person's own, so it stays as it is, repeats and blank lines included.
    public static func adding(_ suggestions: [String], to saved: String) -> String {
        let missing = Self.missing(suggestions, in: saved)
        guard !missing.isEmpty else { return saved }
        // A line break after the last phrase has already started the line for the first suggestion.
        let separator = (saved.last?.isNewline ?? true) ? "" : "\n"
        return saved + separator + missing.joined(separator: "\n")
    }

    /// The phrases as a break reads them, which are also the ones that Settings finds suggestions among.
    private static func phrases(in saved: String) -> [String] {
        saved.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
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
