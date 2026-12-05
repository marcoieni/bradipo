import Foundation

/// When the menu bar shows the countdown. The rest of the time an icon takes its place, which is narrower and
/// doesn't tick.
public enum MenuBarCountdown: String, CaseIterable, Sendable {
    case always
    /// During a break, and from a minute before one.
    case nearBreaks
    case duringBreaks
    case never

    public static let `default` = Self.never

    /// How many seconds before a break `nearBreaks` brings the countdown in, which then reads 1:00. The app wakes for
    /// that moment rather than ticking every second before it (see `BreakTimer.timeUntilNextTick`).
    ///
    /// It's also the minute before a break in which the menu offers to snooze it, which such a snooze has to outlast so
    /// that it only puts the break off (see `BreakTimer.snoozeChoices`). A lead of 2 minutes or more, as for the
    /// countdown's sake, would take that snooze away for the default snooze length of 2 minutes.
    static let nearBreaksLead = 60

    /// The choice that a saved raw value stands for. Nothing saved is the default, and so is text that isn't a
    /// choice, as a preference edited by hand can hold.
    public init(saved: String?) {
        self = saved.flatMap(Self.init(rawValue:)) ?? .default
    }

    /// What Settings calls the choice, in the language of `locale`.
    public func title(in locale: Locale = .interface) -> String {
        switch self {
        case .always: String(bradipo: "Always", locale: locale)
        case .nearBreaks: String(bradipo: "Near and during breaks", locale: locale)
        case .duringBreaks: String(bradipo: "During breaks", locale: locale)
        case .never: String(bradipo: "Never", locale: locale)
        }
    }

    /// Whether the menu bar shows the countdown of `timer`.
    public func isShown(for timer: BreakTimer) -> Bool {
        switch self {
        case .always: true
        case .duringBreaks: timer.phase == .resting
        case .never: false
        case .nearBreaks:
            switch timer.pauseReason {
            // A countdown that stands still isn't on its way to a break, however little it has left.
            case .manual, .outsideWorkingHours, .unavailable: false
            // A meeting or an app in front holds the countdown at zero, with its break due.
            case .meeting, .appInFront, nil: timer.phase == .resting || timer.remainingSeconds <= Self.nearBreaksLead
            }
        }
    }
}
