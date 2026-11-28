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
        let phrases = (saved ?? "").split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return phrases.isEmpty ? [fallback] : phrases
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
