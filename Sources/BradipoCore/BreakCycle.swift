import Foundation

/// The cycle that the schedule repeats, which Settings draws at the top of Rhythm: work intervals and short breaks in
/// turn, up to the long break. With long breaks off, it's one work interval and one short break.
public struct BreakCycle: Equatable, Sendable {
    /// A part of the drawing. The numbers tell apart the parts of the same kind.
    public enum Part: Hashable, Sendable {
        case work(Int), shortBreak(Int)
        /// How many short breaks there are, after the first of them when there are too many to draw. It stands for the
        /// others, and for the work before each.
        case shortBreakCount
        case longBreak
    }

    /// The most short breaks drawn one by one. Someone can choose any number of them, and more than these would leave
    /// no room for the labels.
    private static let mostShortBreaksDrawn = 5

    private let workSeconds: Int
    private let shortBreakSeconds: Int
    /// Nil while long breaks are off.
    private let longBreakSeconds: Int?
    private let shortBreaks: Int

    /// The cycle that the timer runs with these saved numbers. The long break's length is nil while long breaks are
    /// off, which leaves the count of short breaks without a meaning.
    public init(workSeconds: Int, shortBreakSeconds: Int, longBreakSeconds: Int?, shortBreaksBeforeLongBreak: Int) {
        self.workSeconds = ScheduleLimits.seconds(workSeconds)
        self.shortBreakSeconds = ScheduleLimits.seconds(shortBreakSeconds)
        self.longBreakSeconds = longBreakSeconds.map { ScheduleLimits.seconds($0) }
        shortBreaks = longBreakSeconds == nil ? 1 : ScheduleLimits.shortBreaks(shortBreaksBeforeLongBreak)
    }

    /// The parts in the order they're drawn.
    public var parts: [Part] {
        let drawsAll = shortBreaks <= Self.mostShortBreaksDrawn
        let drawn = drawsAll ? shortBreaks : 1
        return (0..<drawn).flatMap { [.work($0), .shortBreak($0)] } + (drawsAll ? [] : [.shortBreakCount])
            + (longBreakSeconds == nil ? [] : [.work(drawn), .longBreak])
    }

    /// How long a part lasts, or nil for the count of short breaks, which isn't a length.
    public func seconds(of part: Part) -> Int? {
        switch part {
        case .work: workSeconds
        case .shortBreak: shortBreakSeconds
        case .shortBreakCount: nil
        case .longBreak: longBreakSeconds
        }
    }

    /// How long the whole cycle lasts. A count of short breaks so high that the length wouldn't fit in an `Int` counts
    /// as the highest that does.
    public var totalSeconds: Int {
        let last = longBreakSeconds.map { workSeconds + $0 } ?? 0
        let pair = workSeconds + shortBreakSeconds
        return last + pair * min(shortBreaks, (.max - last) / pair)
    }

    /// What's written with a part in the drawing: its minutes, such as "20", or "0:20" for a length with seconds, and
    /// "×6" for the count of short breaks.
    public func label(of part: Part) -> String {
        guard let length = seconds(of: part) else { return "×\(shortBreaks)" }
        return length % 60 == 0 ? "\(length / 60)" : String(format: "%d:%02d", length / 60, length % 60)
    }

    /// What a part is, in the language of `locale`, such as "Work interval · 20 min". `length` writes its length.
    public func caption(of part: Part, in locale: Locale = .interface,
                        length: (Int, Locale) -> String = DurationDraft.title) -> String {
        let title = switch part {
        case .work: Setting.workInterval.title(in: locale)
        case .shortBreak: BreakKind.short.title(in: locale)
        case .shortBreakCount: Setting.longBreakFrequency.title(in: locale)
        case .longBreak: BreakKind.long.title(in: locale)
        }
        return "\(title) · \(seconds(of: part).map { length($0, locale) } ?? "\(shortBreaks)")"
    }

    /// How long the whole cycle takes, in the language of `locale`. `length` writes how long.
    public func summary(in locale: Locale = .interface,
                        length: (Int, Locale) -> String = DurationDraft.title) -> String {
        String(bradipo: "The cycle takes \(length(totalSeconds, locale)), then repeats.", locale: locale)
    }

    /// What VoiceOver reads for the drawing, in the language of `locale`. It names each kind of part once, on a line of
    /// its own, rather than each block, with its units in full, as VoiceOver can't expand those of every language.
    public func spoken(in locale: Locale = .interface) -> String {
        let kinds: [Part] = [.work(0), .shortBreak(0)] + (longBreakSeconds == nil ? [] : [.shortBreakCount, .longBreak])
        return (kinds.map { caption(of: $0, in: locale, length: BreakTimer.spoken) }
            + [summary(in: locale, length: BreakTimer.spoken)]).joined(separator: "\n")
    }
}
