import Foundation

/// Finds sections and settings of the settings window by the words in their titles and keywords.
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

    /// How well an item matches the query. A title that's the whole query ranks above any match that `search` finds.
    private enum MatchRank: Int, Comparable {
        case partial, wholeKeyword, foldedWordStart, wordStart, wholeTitle

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// A place in the window: a section, one setting in its section, or a day's row of the working hours.
    public struct Place: Hashable, Sendable {
        public let section: SettingsSection
        /// Nil for the section itself.
        public let setting: Setting?
        /// The day of the working hours, from 1 for Sunday as in `Calendar`, whose row a search for the day's name
        /// points at. Nil for the hours as a whole and for every other place.
        public let weekday: Int?
        /// The place's name in the language of `locale`: its setting's title, or else its section's.
        public func title(in locale: Locale = .interface) -> String {
            setting?.title(in: locale) ?? section.title(in: locale)
        }

        public init(section: SettingsSection, setting: Setting? = nil, weekday: Int? = nil) {
            self.section = section
            self.setting = setting
            self.weekday = weekday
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
    /// The names of the days from Sunday, which the working hours' keywords include.
    private let weekdays: [String]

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
        weekdays = Calendar.current.weekdayNames(in: locale)
    }

    /// Complete titles come first, followed by word starts, keywords that are the whole query, and partial matches.
    /// Sections win ties and are only listed when the query starts the words of their title: "in" finds Work interval
    /// rather than Meetings. When that lists nothing, words that start a section's title can stand for that section, as
    /// in "general updates".
    public static func results(for query: String, in locale: Locale = .interface) -> Results {
        Self(in: locale).results(for: query)
    }

    func results(for query: String) -> Results {
        var hits = hits(for: query, in: entries).map(\.hit)
        // A query that lists anything keeps exactly what it lists.
        if hits.isEmpty { hits = settings(inSectionsNamedIn: query) }
        return Results(sections: hits.filter { $0.place.setting == nil }, settings: hits.filter { $0.place.setting != nil },
                       preview: hits.first?.place)
    }

    /// A place that a search found, with how well it matches.
    private typealias RankedHit = (hit: Hit, rank: MatchRank)

    /// The places of `candidates` that the query finds, those whose title is the whole query first, each with how well
    /// it matches. The `sectionWords` are highlighted where a title has them too.
    private func hits(for query: String, in candidates: [Entry], highlighting sectionWords: [Substring] = [])
        -> [RankedHit] {
        let found = Self.rankedSearch(query, in: candidates, locale: locale, title: \.title, keywords: \.keywords)
        let queryTitle = Self.normalized(query, in: locale)
        var exact: [RankedHit] = []
        var partial: [RankedHit] = []
        for match in found where match.item.place.setting != nil || match.rank >= .foldedWordStart {
            let title = match.item.title
            let place = match.item.place.setting == .workingHours ? day(of: match.item, namedIn: query) : match.item.place
            if Self.normalized(title, in: locale).compare(queryTitle, options: Self.comparison, locale: locale)
                == .orderedSame {
                exact.append((Hit(place: place, matches: [title.startIndex..<title.endIndex]), .wholeTitle))
            } else {
                let sectionMatches = sectionWords.compactMap {
                    Self.range(of: QueryWord($0, locale: locale), in: title, locale: locale)?.range
                }
                partial.append((Hit(place: place, matches: match.matches + sectionMatches), match.rank))
            }
        }
        return exact + partial
    }

    /// The settings of each section that some of the query's words name, found by the other words, as "general updates"
    /// finds Updates in General. Words name a section by starting words of its title, as for the section to be listed,
    /// and are highlighted where the setting's title has them too. The settings come in the order of how well the
    /// other words match them, and then in the sidebar's.
    private func settings(inSectionsNamedIn query: String) -> [Hit] {
        let words = query.split(whereSeparator: \.isWhitespace)
        let found = entries.filter { $0.place.setting == nil }.flatMap { section in
            // A repeated word is highlighted once, as in `search`.
            var seen: Set<Substring> = []
            let sectionWords = words.filter { word in
                seen.insert(word).inserted
                    && Self.range(of: QueryWord(word, locale: locale), in: section.title, locale: locale)
                        .map { $0.rank >= .foldedWordStart } ?? false
            }
            guard !sectionWords.isEmpty else { return [RankedHit]() }
            let sectionSettings = entries.filter { entry in
                entry.place.section == section.place.section && entry.place.setting != nil
            }
            // The other words keep their order and repetitions, which say whether they name one day or two.
            let otherWords = words.filter { !sectionWords.contains($0) }.joined(separator: " ")
            return hits(for: otherWords, in: sectionSettings, highlighting: sectionWords)
        }
        return found.sorted { $0.rank > $1.rank }.map(\.hit)
    }

    /// The working hours, at the row of the day that the query names, as with "Sunday", "sun" or "hours sun". A long
    /// week can have that row out of sight below the others.
    private func day(of hours: Entry, namedIn query: String) -> Place {
        // A word of neither the title nor a day's name, such as the keyword "time", doesn't say which day.
        let words = query.split(whereSeparator: \.isWhitespace).filter { word in
            let word = QueryWord(word, locale: locale)
            return Self.range(of: word, in: hours.title, locale: locale) == nil
                && weekdays.contains { Self.range(of: word, in: $0, locale: locale) != nil }
        }.joined(separator: " ")
        // Names can share words: each Hebrew one starts with "יום", day, and Vietnamese "Thứ Ba" is Tuesday, while
        // "Ba" also starts Saturday's "Bảy" without its accents. So the only day whose whole name is in the query comes
        // first, whatever words are around it, as Tuesday's "Martes" is in Filipino "oras ng Martes", Tuesday's hours.
        // Two whole names, as in Turkish "Pazar Pazartesi", Sunday and Monday, name no one day. Without a whole name,
        // it's the only day whose name has a word starting with each word. A word that starts several names, as
        // Chinese "星期", week, starts each, or that's only inside a name, as "ng" is in Sunday's "Linggo", names no
        // day.
        // Whether the name's words follow one another among the words. As in a title, accents don't count, so a name
        // typed with only some of them is still the name.
        func isNamed(_ name: String, in words: [String]) -> Bool {
            let nameWords = name.split(whereSeparator: \.isWhitespace).map { Self.searchable(String($0), in: locale) }
            return words.indices.dropLast(nameWords.count - 1).contains { start in
                zip(words[start...], nameWords).allSatisfy {
                    $0.compare($1, options: Self.comparison, locale: locale) == .orderedSame
                }
            }
        }
        // Persian writes Tuesday as one word, "سه‌شنبه", but it's often typed "سه شنبه", whose last word is Saturday's
        // whole name, "شنبه". So two words that make a day's name when written together are that name. The comparison
        // ignores the zero-width non-joiner between the parts of "سه‌شنبه".
        var typed: [String] = []
        for word in query.split(whereSeparator: \.isWhitespace).map({ Self.searchable(String($0), in: locale) }) {
            if let last = typed.last, weekdays.contains(where: { isNamed($0, in: [last + word]) }) {
                typed[typed.count - 1] = last + word
            } else {
                typed.append(word)
            }
        }
        let named = weekdays.indices.filter { isNamed(weekdays[$0], in: typed) }
        let starts = Self.search(words, in: Array(weekdays.indices), locale: locale) { weekdays[$0] }
            .filter(\.startsWords)
        let day = named.count == 1 ? named.first : named.isEmpty && starts.count == 1 ? starts.first?.item : nil
        guard let day else { return hours.place }
        return Place(section: hours.place.section, setting: hours.place.setting, weekday: day + 1)
    }

    /// The text as the search compares it, with single spaces between its words.
    private static func normalized(_ text: String, in locale: Locale) -> String {
        Self.searchable(text.split(whereSeparator: \.isWhitespace).joined(separator: " "), in: locale)
    }

    /// The items that every word of the query finds, in their title or else in one of their keywords,
    /// ignoring case, accents, character width and the kind of apostrophe. Each comes with the ranges of its title
    /// that matched.
    ///
    /// Items whose title has a word starting with each word of the query come first, as someone looking for
    /// "in" more likely means "interval" than "login". Word starts that preserve the query's accents come before
    /// those found only by folding them. Then come items with a keyword that is the whole query, before the rest: a
    /// keyword names what it finds, while a word inside one can mean something else, as Czech "záznam", a log, is in
    /// "záznam obrazovky", a screen recording. Ties keep their original order.
    public static func search<Item>(_ query: String, in items: [Item], locale: Locale = .interface, title: (Item) -> String,
                                    keywords: (Item) -> [String] = { _ in [] })
        -> [(item: Item, matches: [Range<String.Index>], startsWords: Bool)] {
        // A keyword says nothing about where the title's words start.
        rankedSearch(query, in: items, locale: locale, title: title, keywords: keywords)
            .map { ($0.item, $0.matches, $0.rank >= .foldedWordStart) }
    }

    /// What `search` finds, in the same order, each with how well it matches.
    private static func rankedSearch<Item>(_ query: String, in items: [Item], locale: Locale, title: (Item) -> String,
                                           keywords: (Item) -> [String])
        -> [(item: Item, matches: [Range<String.Index>], rank: MatchRank)] {
        var seen: Set<Substring> = []
        let words = query.split(whereSeparator: \.isWhitespace).filter { seen.insert($0).inserted }
            .map { QueryWord($0, locale: locale) }
        guard !words.isEmpty else { return [] }
        let wholeQuery = normalized(query, in: locale)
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
            guard everyWordFound else { continue }
            if rank == .partial, keywords(item).contains(where: {
                normalized($0, in: locale).compare(wholeQuery, options: comparison, locale: locale) == .orderedSame
            }) {
                rank = .wholeKeyword
            }
            found.append((item, matches, rank))
        }
        return found.sorted { $0.rank > $1.rank }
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
