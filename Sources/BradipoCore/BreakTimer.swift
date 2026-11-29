import Foundation

public enum ActivityState: Equatable, Sendable {
    case active
    case meeting
    case unavailable
}

public enum PauseReason: Equatable, Sendable {
    case manual, outsideWorkingHours, meeting, unavailable
}

public enum BreakPhase: Equatable, Sendable {
    case working, resting
}

public enum BreakKind: Sendable {
    case short, long

    /// The name of this kind of break, as the menu, the banner and Settings show it.
    public var title: String { self == .short ? "Short break" : "Long break" }
}

/// A change that `BreakTimer.tick` makes as time passes, rather than one the caller asks for.
public enum BreakTransition: Equatable, Sendable {
    /// A break came due and began, possibly after a meeting deferred it.
    case started
    /// A break ran its full length. Time away also ends a break, but that isn't a finish.
    case finished
}

public struct BreakTimer: Sendable {
    public static let defaultLongBreakDuration: TimeInterval = 5 * 60
    public static let defaultShortBreaksBeforeLongBreak = 3

    public var phase: BreakPhase { activeBreak == nil ? .working : .resting }
    /// The current break while resting, or the next scheduled break while working.
    public var breakKind: BreakKind {
        activeBreak?.kind ?? (shortBreaksRemaining == 0 ? .long : .short)
    }
    public private(set) var isManuallyPaused = false
    /// The moment at which a pause by hand ends on its own. Nil while reminders aren't paused by hand, and while
    /// they're paused until someone resumes them.
    ///
    /// It's a moment on the wall clock, unlike the `now` timestamps that the work and break countdowns run on, which
    /// stand still while the Mac sleeps: an hour's pause ends an hour later however much of it the Mac slept through.
    public private(set) var pauseEnd: Date?
    public private(set) var workDuration: TimeInterval
    /// The short break length, including preferences saved before long breaks were introduced.
    public private(set) var breakDuration: TimeInterval
    public private(set) var longBreakDuration: TimeInterval
    public private(set) var shortBreaksBeforeLongBreak: Int
    /// While off, every break is short and none count toward a long break, so turning
    /// long breaks back on starts a new cycle. A long break already in progress keeps running.
    public private(set) var longBreaksEnabled: Bool
    /// Excludes a short break already in progress. A long break starts a new cycle, and so does time away that counts
    /// as one (see `tick`).
    public var shortBreaksRemaining: Int { max(0, shortBreaksBeforeLongBreak - shortBreaksTaken) }
    public var remainingSeconds: Int { Int(ceil(remaining)) }
    public var formattedRemainingTime: String {
        Self.formatted(seconds: remainingSeconds, duration: activeBreak?.duration ?? workDuration)
    }
    /// Also supplies the natural banner width between breaks.
    public var formattedBreakTime: String {
        if activeBreak != nil { return formattedRemainingTime }
        let duration = length(of: breakKind)
        return Self.formatted(seconds: Int(ceil(duration)), duration: duration)
    }

    private static func formatted(seconds: Int, duration: TimeInterval) -> String {
        let format = ceil(duration) < 10 * 60 ? "%d:%02d" : "%02d:%02d"
        return String(format: format, seconds / 60, seconds % 60)
    }
    /// The time left as VoiceOver reads it, such as "4 minutes, 47 seconds remaining", with the units in the language
    /// of `locale`. Read out, "4:47" could pass for a time of day.
    public func spokenRemainingTime(locale: Locale = .interface) -> String {
        let length = Duration.seconds(remainingSeconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide)
            .locale(locale))
        return "\(length) remaining"
    }
    public var timeUntilNextDisplayedSecond: TimeInterval { remaining - Double(remainingSeconds - 1) }
    public var timeUntilNextTick: TimeInterval? {
        switch pauseReason {
        // A call can end without a device notification, so a due break rechecks every second. An ignored app, such as
        // dictation or Discord, can keep the microphone running after the meeting app stops recording, a headset's
        // output can keep it running after its input stops, and nothing observes the camera.
        case .meeting: 1
        case nil: timeUntilNextDisplayedSecond
        // Resuming from the menu ticks, and notifications report the end of each away state. The app also wakes
        // as working hours begin or end, and the end resets a countdown that's paused by hand. It wakes as well
        // when a pause reaches its end.
        case .manual, .outsideWorkingHours, .unavailable: nil
        }
    }
    public var pauseReason: PauseReason? {
        guard phase == .working else { return nil }
        if isManuallyPaused { return .manual }
        if outsideWorkingHours { return .outsideWorkingHours }
        return switch activity {
        case .active: nil
        case .meeting: remaining == 0 ? .meeting : nil
        case .unavailable: .unavailable
        }
    }

    /// Breaks can also start outside working hours, which only keep them from coming due.
    public var canStartBreak: Bool {
        phase == .working && !isManuallyPaused && activity == .active
    }

    /// Whether a tick at `now` would start a break unless a meeting holds it, so the activity sampled for that tick
    /// decides the break. A break that a meeting holds stays due. `continuousTime` is as for `tick`.
    public func isBreakDue(at now: TimeInterval, withinWorkingHours: Bool = true,
                           continuousTime: TimeInterval? = nil) -> Bool {
        // A trial tick on a copy can't drift from what `tick` does.
        var trial = self
        return trial.tick(at: now, activity: .active, withinWorkingHours: withinWorkingHours,
                          continuousTime: continuousTime) == .started
    }

    private var shortBreaksTaken = 0
    private var activeBreak: (kind: BreakKind, duration: TimeInterval)?
    private func length(of kind: BreakKind) -> TimeInterval { kind == .long ? longBreakDuration : breakDuration }
    private var remaining: TimeInterval
    private var lastTick: TimeInterval
    private var activity: ActivityState = .active
    private var outsideWorkingHours = false
    /// When time away began, on the clock that `tick` measures it on. Nil while the Mac isn't away.
    private var awaySince: TimeInterval?

    public init(workDuration: TimeInterval, breakDuration: TimeInterval,
                longBreakDuration: TimeInterval = Self.defaultLongBreakDuration,
                shortBreaksBeforeLongBreak: Int = Self.defaultShortBreaksBeforeLongBreak,
                longBreaksEnabled: Bool = true, now: TimeInterval) {
        precondition(workDuration >= 1 && breakDuration >= 1 && longBreakDuration >= 1 && shortBreaksBeforeLongBreak >= 1)
        self.workDuration = workDuration
        self.breakDuration = breakDuration
        self.longBreakDuration = longBreakDuration
        self.shortBreaksBeforeLongBreak = shortBreaksBeforeLongBreak
        self.longBreaksEnabled = longBreaksEnabled
        remaining = workDuration
        lastTick = now
    }

    /// Supply monotonic timestamps and sample the environment before deciding a break is due.
    ///
    /// Outside working hours no break comes due, and the work interval waits at its full length, so a fresh one
    /// starts when they begin. A break that's running when they end still finishes.
    ///
    /// Time away restarts the work interval, and ends a break that's running without finishing it. If the long break
    /// is next when the Mac is back, and the time away lasted at least the long break's length, it counts as the
    /// long break and starts a new cycle. Time away is measured on `continuousTime`, a clock that, unlike `now`'s,
    /// keeps counting while the Mac sleeps, or on `now` without it. Pass `continuousTime` on every call or on none:
    /// time away that starts on one clock and ends on the other would be measured wrongly.
    @discardableResult
    public mutating func tick(at now: TimeInterval, activity newActivity: ActivityState,
                              withinWorkingHours: Bool = true,
                              continuousTime: TimeInterval? = nil) -> BreakTransition? {
        tick(at: now, activity: newActivity, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime,
             starting: nil)
    }

    /// Starts a break of `kind` if the work interval runs out, so a break taken by hand can win over the scheduled one.
    /// Without a `kind`, it starts the scheduled one.
    private mutating func tick(at now: TimeInterval, activity newActivity: ActivityState, withinWorkingHours: Bool,
                               continuousTime: TimeInterval?, starting kind: BreakKind?) -> BreakTransition? {
        let wasPaused = pauseReason != nil
        let elapsed = max(0, now - lastTick)
        lastTick = max(lastTick, now)
        activity = newActivity
        outsideWorkingHours = !withinWorkingHours
        let awayClock = continuousTime ?? now
        if activity == .unavailable {
            // Each notification while away ticks again, such as a sleep after a lock, so time away starts at the first.
            awaySince = awaySince ?? awayClock
        } else if let start = awaySince {
            awaySince = nil
            // The kind is the one next on return: time away that begins during the last short break of a cycle ends
            // it, which makes the long break next. While long breaks are off, the next break is never long.
            if breakKind == .long && awayClock - start >= longBreakDuration { shortBreaksTaken = 0 }
        }

        switch phase {
        case .working:
            if activity == .unavailable || outsideWorkingHours {
                remaining = workDuration
            } else if pauseReason == nil {
                if !wasPaused { remaining = max(0, remaining - elapsed) }
                if remaining == 0 { start(kind ?? breakKind, at: now) }
            }
            return phase == .resting ? .started : nil
        case .resting:
            remaining -= elapsed
            guard remaining <= 0 || activity == .unavailable else { return nil }
            endBreak(at: now)
            return activity == .unavailable ? nil : .finished
        }
    }

    public mutating func restart(at now: TimeInterval) {
        remaining = activeBreak?.duration ?? workDuration
        isManuallyPaused = false
        pauseEnd = nil
        lastTick = now
    }

    public mutating func endBreak(at now: TimeInterval) {
        guard phase == .resting else { return }
        activeBreak = nil
        restart(at: now)
    }

    /// A pause lasts until `end`, or until it's resumed if there's none. Pausing while already paused only changes
    /// when the pause ends.
    public mutating func setManuallyPaused(_ paused: Bool, until end: Date? = nil, at now: TimeInterval) {
        guard phase == .working else { return }
        pauseEnd = paused ? end : nil
        guard paused != isManuallyPaused else { return }
        isManuallyPaused = paused
        lastTick = now
    }

    /// The end of a pause that lasts `minutes` from `date`, rounded up to the whole minute, so that reminders resume
    /// as the clock shows the time the menu names: an hour from 14:00:45 ends at 15:01.
    public static func endOfPause(lasting minutes: Int, from date: Date, in calendar: Calendar) -> Date {
        let end = date.addingTimeInterval(TimeInterval(minutes * 60))
        guard let minute = calendar.dateInterval(of: .minute, for: end), minute.start != end else { return end }
        return minute.end
    }

    /// Resumes reminders if they're paused until a moment that the wall clock, which reads `date`, has reached.
    /// Call it before a tick, which then goes on as it would after resuming by hand.
    public mutating func resumeIfPauseEnded(by date: Date, at now: TimeInterval) {
        // Not `date >= end`: `Date`'s `>=` is new in macOS 27.2, and CI tests on an older macOS.
        guard let end = pauseEnd, !(date < end) else { return }
        setManuallyPaused(false, at: now)
    }

    /// Starts a break by hand, of `kind` or else the scheduled one, and does nothing during a break. Otherwise the
    /// activity and working hours sampled for it apply first, as on a tick, and the kind asked for wins even if that
    /// sample reaches the deadline or ends the meeting that held a break. A meeting, time away or a pause by hand
    /// still keeps the break from starting, and a long break doesn't start while long breaks are off.
    ///
    /// Unlike a tick, it reports no transition, as a break started by hand plays no sound. `continuousTime` is as
    /// for `tick`.
    public mutating func startBreak(_ kind: BreakKind? = nil, at now: TimeInterval, activity newActivity: ActivityState,
                                    withinWorkingHours: Bool = true, continuousTime: TimeInterval? = nil) {
        // Ticking here could end the break without reporting the finish that the regular tick plays a sound for.
        guard phase == .working else { return }
        if kind == .long && !longBreaksEnabled {
            // The sample still counts, so at the deadline the scheduled break starts as it would on any tick.
            tick(at: now, activity: newActivity, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime)
            return
        }
        // Unless the sample's own tick started it, start it now. Either way it's the kind asked for.
        if tick(at: now, activity: newActivity, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime,
                starting: kind) != .started {
            start(kind ?? breakKind, at: now)
        }
    }

    private mutating func start(_ kind: BreakKind, at now: TimeInterval) {
        guard canStartBreak else { return }
        let duration = length(of: kind)
        activeBreak = (kind, duration)
        shortBreaksTaken = kind == .short && longBreaksEnabled ? shortBreaksTaken + 1 : 0
        remaining = duration
        lastTick = now
    }

    public mutating func configure(
        workDuration: TimeInterval, breakDuration: TimeInterval,
        longBreakDuration: TimeInterval? = nil, shortBreaksBeforeLongBreak: Int? = nil,
        longBreaksEnabled: Bool? = nil, at now: TimeInterval
    ) {
        let longDuration = longBreakDuration ?? self.longBreakDuration
        let shortCount = shortBreaksBeforeLongBreak ?? self.shortBreaksBeforeLongBreak
        precondition(workDuration >= 1 && breakDuration >= 1 && longDuration >= 1 && shortCount >= 1)
        if phase == .working && self.workDuration != workDuration {
            remaining = workDuration
            lastTick = now
        }
        self.workDuration = workDuration
        self.breakDuration = breakDuration
        self.longBreakDuration = longDuration
        self.shortBreaksBeforeLongBreak = shortCount
        self.longBreaksEnabled = longBreaksEnabled ?? self.longBreaksEnabled
        if !self.longBreaksEnabled { shortBreaksTaken = 0 }
    }
}
