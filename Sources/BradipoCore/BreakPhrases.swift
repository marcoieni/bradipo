import Foundation

/// What the break banner says. Settings keeps a list of phrases for each kind of break, and each break's banner
/// shows one of its kind's phrases, picked at random.
public struct BreakPhrases: Sendable {
    /// The phrase that the last banner of each kind of break showed, which the next break of that kind doesn't pick
    /// again.
    private var last: [BreakKind: String] = [:]

    public init() {}

    /// The phrases in the text that Settings saves, which has one on each line. A phrase loses the spaces around
    /// it, and a blank line isn't one. Without any, the default is the only phrase, so the banner is never blank.
    /// - Parameter saved: Nil while nothing is saved or registered for the list, and empty once every phrase is
    ///   deleted from it.
    public static func list(_ saved: String?, default fallback: String) -> [String] {
        let phrases = typed(saved ?? "")
        return phrases.isEmpty ? [fallback] : phrases
    }

    /// Whether the text that Settings saves has a phrase in it. Text of only blank lines has none, so the banner
    /// says just the default, as it does for an empty list.
    public static func hasPhrase(_ saved: String) -> Bool {
        !typed(saved).isEmpty
    }

    /// The phrases typed in the text, without the default.
    private static func typed(_ saved: String) -> [String] {
        saved.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// The text that a kind of break's list holds until something else is saved: a few ideas, one on each line as
    /// if they'd been typed, so the banner says more than which kind of break it is without anyone having to think
    /// of phrases first. A short break has time for something at the desk, and a long one for getting away from it.
    /// None of them says how long to do it for, since breaks can be set to any length. They're in the language of
    /// `locale`.
    public static func initialText(for kind: BreakKind, in locale: Locale = .interface) -> String {
        let phrases: [String.LocalizationValue] = switch kind {
        case .short:
            ["Look at something far away", "Close your eyes", "Blink slowly a few times",
             "Take a few deep breaths", "Roll your shoulders", "Stretch your arms above your head",
             "Unclench your jaw", "Sit up straight"]
        case .long:
            ["Stand up and walk around", "Stretch your back and legs", "Get a glass of water",
             "Make yourself a cup of tea", "Step outside for some air", "Look out of the window"]
        }
        return phrases.map { String(bradipo: $0, locale: locale) }.joined(separator: "\n")
    }

    /// The phrase for a break that's starting: any of its kind's phrases but the one that the last banner of that
    /// kind showed, so none comes twice in a row and two take turns. If there's no other phrase, it's the first.
    /// The text is read each time, so the phrases can change between breaks. The break keeps the phrase, but with
    /// the banner turned off, nobody sees it, so it takes its turn only once `markShown(_:for:)` says a banner
    /// shows it.
    public func pick(for kind: BreakKind, saved: String?, default fallback: String) -> String {
        let phrases = Self.list(saved, default: fallback)
        return phrases.filter { $0 != last[kind] }.randomElement() ?? phrases[0]
    }

    /// Makes a phrase that a banner shows the one that the next break of its kind doesn't pick. A banner that's
    /// turned off and back on during a break shows the same phrase again, which changes nothing.
    public mutating func markShown(_ phrase: String, for kind: BreakKind) {
        last[kind] = phrase
    }
}
