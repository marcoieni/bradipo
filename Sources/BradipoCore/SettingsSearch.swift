import Foundation

/// Finds sections and settings of the settings window by the words in their titles.
public enum SettingsSearch {
    private static let comparison: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]

    private struct QueryWord {
        let text: String
        let hasMarks: Bool

        init(_ word: Substring) {
            text = word.replacingOccurrences(of: "’", with: "'")
            // Expose marks in composed letters such as “ã” and width variants such as the voicing mark in “ｶﾞ”.
            hasMarks = text.decomposedStringWithCompatibilityMapping.rangeOfCharacter(from: .nonBaseCharacters) != nil
        }
    }

    private enum MatchRank: Int, Comparable {
        case partial, foldedWordStart, wordStart

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// A place in the window: a section, or one setting in its section.
    public struct Place: Hashable, Sendable {
        public let section: SettingsSection
        /// Nil for the section itself.
        public let setting: Setting?
        /// The place's name in the language of `locale`: its setting's title, or else its section's.
        public func title(in locale: Locale = .interface) -> String {
            setting?.title(in: locale) ?? section.title(in: locale)
        }

        public init(section: SettingsSection, setting: Setting? = nil) {
            self.section = section
            self.setting = setting
        }
    }

    /// A place that a search found.
    public struct Hit: Sendable {
        public let place: Place
        /// The parts of the place's title, in the language that the search was in, that the query matched.
        public let matches: [Range<String.Index>]

        public init(place: Place, matches: [Range<String.Index>] = []) {
            self.place = place
            self.matches = matches
        }
    }

    /// The sidebar lists sections and settings separately. The preview opens the best result across both groups.
    public struct Results: Sendable {
        public let sections: [Hit]
        public let settings: [Hit]
        public let preview: Place?
    }

    /// Complete titles come first, followed by word starts and partial matches. Sections win ties and are only
    /// listed when the query starts the words of their title: "in" finds Work interval rather than Meetings.
    public static func results(for query: String, in locale: Locale = .interface) -> Results {
        let sections = SettingsSection.allCases.map { Place(section: $0) }
        let settings = SettingsSection.allCases.flatMap { section in
            section.groups.joined().map { Place(section: section, setting: $0) }
        }
        let found = search(query, in: sections + settings, locale: locale, title: { $0.title(in: locale) }) {
            $0.setting?.keywords(in: locale) ?? []
        }

        func normalized(_ text: String) -> String {
            text.split(whereSeparator: \.isWhitespace).joined(separator: " ").replacingOccurrences(of: "’", with: "'")
        }
        let queryTitle = normalized(query)
        var exact: [Hit] = []
        var partial: [Hit] = []
        for match in found where match.item.setting != nil || match.startsWords {
            let title = match.item.title(in: locale)
            if normalized(title).compare(queryTitle, options: comparison, locale: locale) == .orderedSame {
                exact.append(Hit(place: match.item, matches: [title.startIndex..<title.endIndex]))
            } else {
                partial.append(Hit(place: match.item, matches: match.matches))
            }
        }
        let hits = exact + partial
        return Results(sections: hits.filter { $0.place.setting == nil }, settings: hits.filter { $0.place.setting != nil },
                       preview: hits.first?.place)
    }

    /// The items that every word of the query finds, in their title or else in one of their keywords,
    /// ignoring case, accents, character width and the kind of apostrophe. Each comes with the ranges of its title
    /// that matched.
    ///
    /// Items whose title has a word starting with each word of the query come first, as someone looking for
    /// "in" more likely means "interval" than "login". Word starts that preserve the query's accents come before
    /// those found only by folding them. Ties keep their original order.
    public static func search<Item>(_ query: String, in items: [Item], locale: Locale = .interface, title: (Item) -> String,
                                    keywords: (Item) -> [String] = { _ in [] })
        -> [(item: Item, matches: [Range<String.Index>], startsWords: Bool)] {
        let words = query.split(whereSeparator: \.isWhitespace).map(QueryWord.init)
        guard !words.isEmpty else { return [] }
        var found: [(item: Item, matches: [Range<String.Index>], rank: MatchRank)] = []
        for item in items {
            let title = title(item)
            var matches: [Range<String.Index>] = []
            var rank = MatchRank.wordStart
            let everyWordFound = words.allSatisfy { word in
                if let match = range(of: word, in: title, locale: locale) {
                    matches.append(match.range)
                    rank = min(rank, match.rank)
                    return true
                }
                rank = .partial
                return keywords(item).contains { range(of: word, in: $0, locale: locale) != nil }
            }
            if everyWordFound { found.append((item, matches, rank)) }
        }
        return found.sorted { $0.rank > $1.rank }.map { ($0.item, $0.matches, $0.rank != .partial) }
    }

    /// The first place a word starts with the query's spelling, then a folded word start, then any occurrence. The
    /// straight apostrophe that a keyboard types finds the typographic one of a title, as in "all’inizio", and the
    /// other way round.
    private static func range(of word: QueryWord, in text: String, locale: Locale)
        -> (range: Range<String.Index>, rank: MatchRank)? {
        let searched = text.replacingOccurrences(of: "’", with: "'")
        // Each apostrophe is one UTF-16 unit, so a range of `searched` has the same UTF-16 offsets in the text.
        func inText(_ range: Range<String.Index>) -> Range<String.Index> {
            let offset = { searched.utf16.distance(from: searched.startIndex, to: $0) }
            return text.utf16.index(text.startIndex, offsetBy: offset(range.lowerBound))
                ..< text.utf16.index(text.startIndex, offsetBy: offset(range.upperBound))
        }
        // Japanese and Chinese can start another word without a space, as in "休憩画面" (break screen).
        lazy var wordStarts: Set<String.Index> = {
            var starts: Set<String.Index> = []
            searched.enumerateSubstrings(in: searched.startIndex..<searched.endIndex,
                                         options: [.byWords, .substringNotRequired]) { _, range, _, _ in
                starts.insert(range.lowerBound)
            }
            return starts
        }()
        var first: Range<String.Index>?
        var foldedStart: Range<String.Index>?
        var rest = searched.startIndex..<searched.endIndex
        while !rest.isEmpty,
              let found = searched.range(of: word.text, options: comparison, range: rest, locale: locale), !found.isEmpty {
            // A Foundation match may start or end inside a Swift Character, as in a Malayalam conjunct.
            // Use Swift's boundaries for both the highlight and the next search position.
            var start = found.lowerBound
            while start.samePosition(in: searched) == nil { searched.utf16.formIndex(before: &start) }
            var end = found.upperBound
            while end.samePosition(in: searched) == nil { searched.utf16.formIndex(after: &end) }
            let characters = start..<end
            if found.lowerBound == start,
               start == searched.startIndex || !searched[searched.index(before: start)].isLetter
                || wordStarts.contains(start) {
                if !word.hasMarks || searched[found].compare(
                    word.text, options: comparison.subtracting(.diacriticInsensitive), locale: locale
                ) == .orderedSame {
                    return (inText(characters), .wordStart)
                }
                foldedStart = foldedStart ?? characters
            }
            first = first ?? characters
            rest = searched.index(after: start)..<searched.endIndex
        }
        if let foldedStart { return (inText(foldedStart), .foldedWordStart) }
        return first.map { (inText($0), .partial) }
    }
}
