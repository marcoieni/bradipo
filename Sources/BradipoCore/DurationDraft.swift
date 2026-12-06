import Foundation

/// The minutes and seconds typed into a settings row for a length that isn't a preset.
///
/// The row saves the length only once the person is done with both fields. Saving each field on its own
/// would run lengths nobody asked for, such as 0:00 on the way from 1:00 to 0:30.
public struct DurationDraft: Equatable, Sendable {
    public var minutes: String
    public var seconds: String

    /// The fields showing a length in seconds.
    public init(_ duration: Int) {
        minutes = String(duration / 60)
        seconds = String(duration % 60)
    }

    public init(minutes: String, seconds: String) {
        self.minutes = minutes
        self.seconds = seconds
    }

    /// The length in seconds the fields ask for. A number outside its field's range is held to it, so a slip such as
    /// 120 minutes saves the limit that was hit, which the pop-up then shows. An empty field counts as 0, as its
    /// placeholder shows.
    /// It's nil for text that isn't a whole number, for a number too big for `Int` such as twenty 9s, and for 0:00.
    /// Return then keeps the fields open and says what to type, and leaving them keeps the saved length.
    public var duration: Int? {
        guard let minutes = Self.number(minutes, in: 0...99), let seconds = Self.number(seconds, in: 0...59),
              minutes + seconds > 0 else { return nil }
        return minutes * 60 + seconds
    }

    /// What the row says when Return can't save the fields, or nil when it can. It names the shortest and longest
    /// lengths the fields take, 0:01 and 99:59, the same limits as `ScheduleLimits.seconds`. A length that can be off
    /// is turned off in its pop-up rather than typed as 0:00.
    public var problem: String? {
        duration == nil ? String(bradipo: "Enter a length from 0:01 to 99:59.") : nil
    }

    /// A length in the units of the fields, such as "7 min 30 sec", for the pop-up beside them, in the language of
    /// `locale`.
    public static func title(_ duration: Int, in locale: Locale = .interface) -> String {
        switch (duration / 60, duration % 60) {
        case let (0, seconds): String(bradipo: "\(number: seconds) sec", locale: locale)
        case let (minutes, 0): String(bradipo: "\(number: minutes) min", locale: locale)
        case let (minutes, seconds): String(bradipo: "\(number: minutes) min \(number: seconds) sec", locale: locale)
        }
    }

    private static func number(_ text: String, in range: ClosedRange<Int>) -> Int? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Int parses ASCII digits, while a keyboard can enter the same duration as ۷:۳۰.
        let digits = text.unicodeScalars.map { scalar in
            if scalar.properties.numericType == .decimal, let digit = scalar.properties.numericValue {
                return String(Int(digit))
            }
            return String(scalar)
        }.joined()
        guard let number = digits.isEmpty ? 0 : Int(digits) else { return nil }
        return min(range.upperBound, max(range.lowerBound, number))
    }
}
