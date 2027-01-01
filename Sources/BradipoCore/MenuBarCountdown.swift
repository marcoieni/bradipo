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
    static let nearBreaksLead = 60

    /// The choice that a saved raw value stands for. Nothing saved is the default, and so is text that isn't a
    /// choice, as a preference edited by hand can hold.
    public init(saved: String?) {
        self = saved.flatMap(Self.init(rawValue:)) ?? .default
    }

    public func isShown(for timer: BreakTimer) -> Bool {
        switch self {
        case .always: true
        case .duringBreaks: timer.phase == .resting
        case .never: false
        case .nearBreaks:
            switch timer.pauseReason {
            // A countdown that stands still isn't on its way to a break, however little it has left.
            case .manual, .outsideWorkingHours, .unavailable: false
            // A meeting or an app holds the countdown at zero, with its break due.
            case .meeting, .appInFront, .appOpen, nil:
                timer.phase == .resting || timer.remainingSeconds <= Self.nearBreaksLead
            }
        }
    }

    /// Whether the menu bar shows the countdown at `moment`, rather than the sloth. Each choice but `never` shows it
    /// from a moment of its own, and at each moment after that one.
    public func isShown(at moment: Moment) -> Bool {
        firstMoment.map { $0.rawValue <= moment.rawValue } ?? false
    }

    /// The choice once Settings shows the countdown at `moment`, or the sloth if not `shown`. As no choice shows the
    /// countdown at a moment and not at a later one, showing it at a moment shows it at the later ones too, and showing
    /// the sloth shows it at the earlier ones. The other moments keep what they show, so choosing what a moment already
    /// shows changes nothing.
    public func showing(_ shown: Bool, at moment: Moment) -> Self {
        guard shown != isShown(at: moment) else { return self }
        return Self(firstMoment: shown ? moment : Moment(rawValue: moment.rawValue + 1))
    }

    /// The moment from which the countdown shows, or nil if it never does.
    private var firstMoment: Moment? {
        switch self {
        case .always: .working
        case .nearBreaks: .nearBreak
        case .duringBreaks: .duringBreak
        case .never: nil
        }
    }

    private init(firstMoment: Moment?) {
        self = switch firstMoment {
        case .working: .always
        case .nearBreak: .nearBreaks
        case .duringBreak: .duringBreaks
        case nil: .never
        }
    }

    /// The moments that Settings shows the sloth or the countdown for, a row each, in the order they come: while
    /// working, in the minute before a break, and during the break.
    public enum Moment: Int, CaseIterable, Sendable {
        case working, nearBreak, duringBreak

        /// The countdown as the menu bar shows it at this moment, which Settings draws in the moment's row.
        public var sampleTime: String {
            sample.formattedRemainingTime
        }

        /// The timer at this moment, with the lengths bradipo starts with, so the countdown reads as it does for most
        /// people.
        var sample: BreakTimer {
            Self.samples[rawValue]
        }

        private static let samples: [BreakTimer] = {
            let work = BreakTimer.defaultWorkDuration
            var timer = BreakTimer(workDuration: work, breakDuration: BreakTimer.defaultShortBreakDuration, now: 0)
            // Some seconds in, here and in the break, so that each reads as a countdown under way rather than as the
            // length it starts from.
            timer.tick(at: 18, activity: .active)
            let working = timer
            // A second into the lead of `nearBreaks`, so that it shows the countdown however long the lead is.
            timer.tick(at: work - TimeInterval(MenuBarCountdown.nearBreaksLead) + 1, activity: .active)
            let nearBreak = timer
            // The break starts as the work interval runs out.
            timer.tick(at: work, activity: .active)
            timer.tick(at: work + 15, activity: .active)
            return [working, nearBreak, timer]
        }()
    }
}
