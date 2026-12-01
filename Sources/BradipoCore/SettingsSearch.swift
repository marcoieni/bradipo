import Foundation

/// Finds sections and settings of the settings window by the words in their titles.
public struct SettingsSearch: Sendable {
    private static let comparison: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]

    private struct QueryWord {
        let text: String
        let hasMarks: Bool

        init(_ word: Substring, locale: Locale) {
            text = SettingsSearch.searchable(String(word), in: locale)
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

    private struct Entry: Sendable {
        let place: Place
        let title: String
        let keywords: [String]
    }

    let locale: Locale
    private let entries: [Entry]

    /// Resolve the labels once per locale for the settings window. Looking them up on every keystroke can stall typing.
    init(in locale: Locale) {
        self.locale = locale
        let sections = SettingsSection.allCases.map { Place(section: $0) }
        let settings = SettingsSection.allCases.flatMap { section in
            section.groups.joined().map { Place(section: section, setting: $0) }
        }
        entries = (sections + settings).map {
            Entry(place: $0, title: $0.title(in: locale), keywords: $0.setting?.keywords(in: locale) ?? [])
        }
    }

    /// Complete titles come first, followed by word starts and partial matches. Sections win ties and are only
    /// listed when the query starts the words of their title: "in" finds Work interval rather than Meetings.
    public static func results(for query: String, in locale: Locale = .interface) -> Results {
        Self(in: locale).results(for: query)
    }

    func results(for query: String) -> Results {
        let found = Self.search(query, in: entries, locale: locale, title: \.title, keywords: \.keywords)
        func normalized(_ text: String) -> String {
            Self.searchable(text.split(whereSeparator: \.isWhitespace).joined(separator: " "), in: locale)
        }
        let queryTitle = normalized(query)
        var exact: [Hit] = []
        var partial: [Hit] = []
        for match in found where match.item.place.setting != nil || match.startsWords {
            let title = match.item.title
            if normalized(title).compare(queryTitle, options: Self.comparison, locale: locale) == .orderedSame {
                exact.append(Hit(place: match.item.place, matches: [title.startIndex..<title.endIndex]))
            } else {
                partial.append(Hit(place: match.item.place, matches: match.matches))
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
        var seen: Set<Substring> = []
        let words = query.split(whereSeparator: \.isWhitespace).filter { seen.insert($0).inserted }
            .map { QueryWord($0, locale: locale) }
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

    // Foundation's width-insensitive substring search can miss voiced kana across widths, e.g. ﾊﾞﾅｰ in バナー.
    // Width folding and the apostrophe substitution preserve UTF-16 offsets into the displayed title.
    private static func searchable(_ text: String, in locale: Locale, preservingOffsets: Bool = false) -> String {
        let folded = text.folding(options: .widthInsensitive, locale: nil).replacingOccurrences(of: "’", with: "'")
        // Foundation's diacritic-insensitive search strips the dot from İ before folding its case, so in Turkish
        // RİTİM misses Ritim and finds dotless ı. Lowercase that letter first in the languages that distinguish them.
        switch locale.language.languageCode {
        case .turkish, .azerbaijani:
            // In queries and spelling comparisons, both representations of İ become the same i.
            // Only the text we locate ranges in needs to keep the combining dot's UTF-16 offset.
            if !preservingOffsets { return folded.replacingOccurrences(of: "İ", with: "i") }
            return folded.replacingOccurrences(of: "İ", with: "i", options: .literal)
                .replacingOccurrences(of: "I\u{307}", with: "i\u{307}", options: .literal)
        default: return folded
        }
    }

    private static func wholeCharacters(_ range: Range<String.Index>, in text: String) -> Range<String.Index> {
        var start = range.lowerBound
        while start.samePosition(in: text) == nil { text.utf16.formIndex(before: &start) }
        var end = range.upperBound
        while end.samePosition(in: text) == nil { text.utf16.formIndex(after: &end) }
        return start..<end
    }

    /// The first place a word starts with the query's spelling, then a folded word start, then any occurrence. The
    /// straight apostrophe that a keyboard types finds the typographic one of a title, as in "all’inizio", and the
    /// other way round.
    private static func range(of word: QueryWord, in text: String, locale: Locale)
        -> (range: Range<String.Index>, rank: MatchRank)? {
        let searched = searchable(text, in: locale, preservingOffsets: true)
        func matchesSpelling(_ range: Range<String.Index>) -> Bool {
            guard word.hasMarks else { return true }
            let source = (text as NSString).substring(with: NSRange(range, in: searched))
            return searchable(source, in: locale).compare(
                word.text, options: comparison.subtracting(.diacriticInsensitive), locale: locale
            ) == .orderedSame
        }
        func inText(_ range: Range<String.Index>) -> Range<String.Index> {
            let start = String.Index(utf16Offset: range.lowerBound.utf16Offset(in: searched), in: text)
            let end = String.Index(utf16Offset: range.upperBound.utf16Offset(in: searched), in: text)
            return wholeCharacters(start..<end, in: text)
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
            // A Foundation match may start inside a Swift Character, as in a Malayalam conjunct.
            // Walk characters here. Expand the highlight in the original title, where the boundaries can differ.
            let start = wholeCharacters(found, in: searched).lowerBound
            if found.lowerBound == start,
               start == searched.startIndex || !searched[searched.index(before: start)].isLetter
                || wordStarts.contains(start) {
                if matchesSpelling(found) {
                    return (inText(found), .wordStart)
                }
                foldedStart = foldedStart ?? found
            }
            first = first ?? found
            rest = searched.index(after: start)..<searched.endIndex
        }
        if let foldedStart { return (inText(foldedStart), .foldedWordStart) }
        return first.map { (inText($0), .partial) }
    }
}
