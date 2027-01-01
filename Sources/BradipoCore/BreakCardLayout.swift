import CoreGraphics

/// How a break banner that's large enough for its phrase and its buttons at once draws them.
///
/// At its default size, a banner has room for one of the two, so its buttons take the phrase's place while the pointer
/// is on it. Once someone has enlarged it enough for the buttons to fit beside the phrase or below it, with neither
/// smaller than at the default size, both stay in view. A banner can also be enlarged to be read from afar, so the
/// phrase gives up at most a fifth of its size for the buttons. Otherwise, they wait for a larger banner.
///
/// It all follows from the banner's size and from what its parts measure as it's made, never from the pointer or the
/// time left. So nothing moves as the seconds go by, as a minute is added or as the pointer comes.
public struct BreakCardLayout: Equatable, Sendable {
    /// What the parts of a banner measure at its natural size, where everything has its default size.
    public struct Parts: Equatable, Sendable {
        /// The whole banner, which shows either the phrase or the buttons.
        public let card: CGSize
        /// The phrase on one line, however long that makes it.
        public let phraseLine: CGSize
        /// The phrase as the banner shows it at its natural size, on up to two lines.
        public let phraseWidth: CGFloat
        /// The narrowest that the phrase can be without more of it being cut off, or more lines, than at the natural
        /// size. It's wider than `phraseWidth` only for a phrase that's cut off there, which then shows in full.
        public let wholePhraseWidth: CGFloat
        public let buttons: CGSize

        public init(card: CGSize, phraseLine: CGSize, phraseWidth: CGFloat, wholePhraseWidth: CGFloat,
                    buttons: CGSize) {
            self.card = card
            self.phraseLine = phraseLine
            self.phraseWidth = phraseWidth
            self.wholePhraseWidth = wholePhraseWidth
            self.buttons = buttons
        }

        /// What the sloth, the time and the space around them take of the banner's width. The rest is as wide as the
        /// wider of the phrase and the buttons.
        fileprivate var surroundings: CGFloat { card.width - max(phraseWidth, buttons.width) }
    }

    public enum Place: Sendable {
        case besidePhrase
        case belowPhrase
    }

    /// Where the buttons are.
    public let place: Place
    /// The size of the sloth and the time, as a multiple of their default size.
    public let scale: CGFloat
    public let phraseScale: CGFloat
    public let buttonScale: CGFloat
    /// The space between the phrase and the buttons.
    public let spacing: CGFloat
    /// How wide the buttons are beside the phrase. Below it, they spread over all the room there, as in its place. Nil
    /// then.
    public let buttonsWidth: CGFloat?
    /// The width of all that the banner shows, from the space before the sloth to the one after the time.
    public let width: CGFloat

    /// Nil if a banner of `size` doesn't have room for the phrase and the buttons at once.
    public init?(of parts: Parts, in size: CGSize) {
        // How large the banner draws everything when it shows only one of the two.
        let scale = min(size.width / parts.card.width, size.height / parts.card.height)
        let layouts = [Self(beside: parts, in: size, scale: scale),
                       Self(below: parts, in: size, scale: scale, phraseLines: 1),
                       Self(below: parts, in: size, scale: scale, phraseLines: 2)].compactMap { $0 }
        // The one with the larger phrase and buttons, taken together. Going by either alone, a little more of it could
        // cost a lot of the other.
        guard let largest = layouts.max(by: { $0.phraseScale * $0.buttonScale < $1.phraseScale * $1.buttonScale })
        else { return nil }
        self = largest
    }

    /// The sloth and the time shrink with a phrase that makes room for buttons beside it, as they're on its line.
    private init?(beside parts: Parts, in size: CGSize, scale: CGFloat) {
        let spacing: CGFloat = 12
        guard let scales = Self.share(size.width, phrase: parts.surroundings + parts.wholePhraseWidth + spacing,
                                      buttons: parts.buttons.width, scale: scale, largest: scale) else { return nil }
        place = .besidePhrase
        self.scale = scales.phrase
        phraseScale = scales.phrase
        buttonScale = scales.buttons
        self.spacing = spacing * phraseScale
        let buttonsWidth = parts.buttons.width * buttonScale
        self.buttonsWidth = buttonsWidth
        let others = parts.surroundings * phraseScale + self.spacing + buttonsWidth
        // A phrase of two lines takes what the others leave, up to all it needs for one.
        width = min(others + parts.phraseLine.width * phraseScale, size.width)
    }

    /// A phrase that takes two lines at the natural size can also go on one that's smaller, which leaves the buttons
    /// more room. That's for a phrase that fits by giving up no more of its size than it may. A longer one would only
    /// fit in a wide banner, where the buttons would go from beside it to below it and back as the banner is widened.
    private init?(below parts: Parts, in size: CGSize, scale: CGFloat, phraseLines: Int) {
        let fitsOnOneLine = parts.phraseLine.width * Self.smallestPhrase <= max(parts.phraseWidth, parts.buttons.width)
        guard phraseLines == 2 || fitsOnOneLine else { return nil }
        let room = size.width - parts.surroundings * scale
        // A phrase that fits on one line has room for the least of its size, which the division can round to just
        // below. The buttons would then come and go as the banner is resized.
        let oneLine = min(scale, max(room / parts.phraseLine.width, scale * Self.smallestPhrase))
        let largest = phraseLines == 1 ? oneLine : scale
        // The buttons come with the space between them and the phrase, and above and below the two.
        guard let scales = Self.share(size.height, phrase: CGFloat(phraseLines) * parts.phraseLine.height,
                                      buttons: parts.buttons.height + 18, scale: scale, largest: largest)
        else { return nil }
        place = .belowPhrase
        self.scale = scale
        phraseScale = scales.phrase
        buttonScale = scales.buttons
        spacing = 4 * buttonScale
        buttonsWidth = nil
        // The sloth and the time stay where they are with only one of the two, unless the phrase needs more.
        let line = min(parts.phraseLine.width * phraseScale, room)
        width = min(max(parts.card.width * scale, parts.surroundings * scale + line), size.width)
    }

    /// The least of the size it has alone that the phrase keeps to make room for the buttons.
    ///
    /// Less would be a lot to lose for someone who reads the banner from afar. With any more, a banner with room for
    /// its buttons beside a phrase of one line would lose them as it's made taller, until there's room below.
    private static let smallestPhrase: CGFloat = 0.8

    /// How large the phrase and the buttons are if they share `length`, of which they take `phrase` and `buttons` at
    /// their default size. The phrase comes first, as large as it can be with the buttons at their default size. What
    /// it then leaves makes the buttons larger, up to the phrase's size. Nil if the phrase would be smaller than its
    /// default size, or than `smallestPhrase` of `scale`, which it has without the buttons.
    private static func share(_ length: CGFloat, phrase: CGFloat, buttons: CGFloat, scale: CGFloat,
                              largest: CGFloat) -> (phrase: CGFloat, buttons: CGFloat)? {
        let fitting = (length - buttons) / phrase
        guard min(largest, fitting) >= max(1, scale * smallestPhrase) else { return nil }
        // Exactly 1, rather than what's left divided by what they take. That can round to a little more, and then a
        // banner that's being resized would go back and forth between two layouts whose buttons have the same size.
        guard fitting > largest else { return (fitting, 1) }
        return (largest, max(1, min(largest, (length - phrase * largest) / buttons)))
    }
}
