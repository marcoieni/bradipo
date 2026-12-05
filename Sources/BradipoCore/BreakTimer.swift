import Foundation

public enum ActivityState: Equatable, Sendable {
    case active
    case meeting
    /// The app of this name is in front, and it's one that holds breaks, as chosen in Settings. Like a meeting, it
    /// holds a break that's due and leaves the countdown and a break that's running alone.
    case appInFront(String)
    case unavailable
}

public enum PauseReason: Equatable, Sendable {
    case manual, outsideWorkingHours, meeting, unavailable
    /// The app of this name is in front and holds a break that's due.
    case appInFront(String)
}

public enum BreakPhase: Equatable, Sendable {
    case working, resting
}

public enum BreakKind: Sendable {
    case short, long

    /// The name of this kind of break in the language of `locale`, as the menu, the banner and Settings show it.
    public func title(in locale: Locale = .interface) -> String {
        self == .short ? String(bradipo: "Short break", locale: locale) : String(bradipo: "Long break", locale: locale)
    }
}

/// A change that `BreakTimer.tick` makes as time passes, rather than one the caller asks for.
public enum BreakTransition: Equatable, Sendable {
    /// A break came due and began, possibly after a meeting deferred it.
    case started
    /// A break ran its full length. Time away also ends a break, but that isn't a finish.
    case finished
}

public struct BreakTimer: Sendable {
    public static let defaultWorkDuration: TimeInterval = 20 * 60
    public static let defaultShortBreakDuration: TimeInterval = 2 * 60
    public static let defaultLongBreakDuration: TimeInterval = 5 * 60
    public static let defaultShortBreaksBeforeLongBreak = 2
    public static let defaultSnoozeDuration: TimeInterval = 120
    /// The snooze lengths that Settings lists, and that the banner and the menu offer for one snooze.
    public static let snoozePresets: [TimeInterval] = [20, 60, 120, 300, 600]
    /// How far the − and + buttons, in the menu and on the banner, move the countdown: a minute.
    public static let countdownStep: TimeInterval = 60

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
    /// The snooze length as set, which `snoozeLength` keeps within the work interval.
    public private(set) var snoozeDuration: TimeInterval
    /// How long a break that's snoozed now stays away: the snooze length, but no longer than the work interval, so the
    /// countdown in the menu bar keeps the width of the work interval's.
    ///
    /// Nil outside working hours, as the last tick found them. A break can run then, if it was started by hand or was
    /// running as they ended. Snoozing it then starts no snooze: the work countdown waits at its full length, as it
    /// does outside working hours, and a break of its kind comes a full work interval after they begin.
    public var snoozeLength: TimeInterval? { snoozeLength(for: snoozeDuration) }
    /// How long a break that's snoozed for `length` stays away, which is as `snoozeLength` is for the length set.
    private func snoozeLength(for length: TimeInterval) -> TimeInterval? {
        outsideWorkingHours ? nil : min(length, workDuration)
    }
    /// The lengths that the banner and the menu offer to snooze a break for, shortest first.
    ///
    /// During a break, they're `snoozeLength` and the presets that are no longer than the work interval, which is as
    /// long as a snooze lasts. There's none outside working hours, where no snooze has a length.
    ///
    /// Between breaks, there are some only in the minute before a break, while the countdown runs down to it (see
    /// `isBreakNear`), and only those longer than that minute: however much of the minute is left, the break then
    /// comes later than it would have. A shorter one, such as the 20 seconds of a snooze length set that short, could
    /// bring it sooner. A work interval of a minute or less leaves none, as no snooze lasts longer than the interval.
    public var snoozeChoices: [TimeInterval] {
        guard let snoozeLength, phase == .resting || isBreakNear else { return [] }
        let lengths = Set(Self.snoozePresets.filter { $0 <= workDuration } + [snoozeLength])
        return lengths.filter { phase == .resting || Self.putsBreakOff($0) }.sorted()
    }
    /// Whether `snoozeChoices` has a length besides `snoozeLength`, for the arrow on the banner's snooze button and the
    /// item below the menu's snooze action to offer during a break. A work interval shorter than every other preset
    /// leaves none.
    ///
    /// Before a break, the countdown's row in the menu offers a snooze control while there's such a length or
    /// `canSnooze`. A snooze length of a minute or less isn't among the lengths then, so the control's button is off,
    /// and its chevron offers the longer lengths alone.
    public var hasSnoozeChoice: Bool { snoozeChoices.contains { $0 != snoozeLength } }
    /// Whether the work countdown is running down to a break of the kind that was snoozed, which is next, whether it
    /// was snoozed as it ran or before it started. A countdown that starts over, as after time away, ends the snooze,
    /// and so does a break that starts.
    public private(set) var isSnoozed = false
    /// Whether the menu offers to snooze the break for `snoozeLength`: with its snooze action during a break, and with
    /// the snooze button in the countdown's row before one. The `snooze-break` link does the same, and so does the
    /// banner's snooze button during a break.
    ///
    /// It does during a break. Between breaks, it does in the minute before one, while the countdown runs down to it,
    /// as an alarm can be snoozed before it rings, if the snooze length is among the `snoozeChoices` then, which are
    /// longer than that minute. `hasSnoozeChoice` says whether the menu offers other lengths, which it can do also
    /// when it doesn't offer this one.
    public var canSnooze: Bool {
        phase == .resting || snoozeLength.map { snoozeChoices.contains($0) } ?? false
    }
    /// Whether the countdown is running down to a break that's at most a minute away: in the minute in which "Near and
    /// during breaks" brings the countdown into the menu bar, and in which the menu offers to snooze the break before
    /// it starts.
    ///
    /// A countdown that stands still isn't, however little it has left: while reminders are paused by hand, while
    /// the Mac is away, and outside working hours, where the countdown waits at its full length anyway. Neither is a
    /// break that's due and that a meeting or an app in front holds. It waits for them already, and starts as soon as
    /// they let it. A snooze would put it off only if they let it go within the snooze, which nobody can tell, while
    /// the menu would call it snoozed all the same.
    private var isBreakNear: Bool {
        phase == .working && pauseReason == nil && remainingSeconds <= MenuBarCountdown.nearBreaksLead
    }
    /// Whether a snooze of `length` in the minute before a break puts the break off however much of that minute is
    /// left, which takes one longer than the minute.
    private static func putsBreakOff(_ length: TimeInterval) -> Bool {
        length > TimeInterval(MenuBarCountdown.nearBreaksLead)
    }
    public var remainingSeconds: Int { Int(ceil(remaining)) }
    public var formattedRemainingTime: String {
        Self.formatted(seconds: remainingSeconds, duration: activeBreak?.duration ?? workDuration)
    }
    /// How much of the running break is left at `now`, from 1 as the break starts to 0 as it ends. The banner draws
    /// its tide by it, also between ticks: `now` is a moment on the clock the timer is ticked by, and one before the
    /// last tick counts as that tick. It's 1 between breaks.
    public func fractionOfBreakLeft(at now: TimeInterval) -> Double {
        guard let duration = activeBreak?.duration else { return 1 }
        return min(1, max(0, breakLeft(at: now) / duration))
    }
    /// What's left of the running break at `now`, which is 0 or less once it has run out. A moment before the last
    /// tick counts as that tick.
    private func breakLeft(at now: TimeInterval) -> TimeInterval { remaining - max(0, now - lastTick) }
    /// How long the banner waits between drawings of its tide, so that the edge moves about a pixel each time across a
    /// banner `pixels` wide, but no more often than 30 times a second. On a Retina display and a banner 341 points
    /// wide, that's 30 times a second for a 20-second break and about twice a second for a 5-minute one. Between
    /// breaks, it's for the break that's next: the banner that's only measured draws a tide too, standing still.
    public func tideRedrawInterval(bannerWidthInPixels pixels: Double) -> TimeInterval {
        let duration = activeBreak?.duration ?? length(of: breakKind)
        return max(1.0 / 30, duration / max(1, pixels))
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
    /// The time left as VoiceOver reads it, such as "4 minutes, 47 seconds remaining", in the language of `locale`.
    /// Read out, "4:47" could pass for a time of day.
    public func spokenRemainingTime(locale: Locale = .interface) -> String {
        String(bradipo: "\(Self.spoken(seconds: remainingSeconds, locale: locale)) remaining", locale: locale)
    }

    /// A length as VoiceOver reads it, such as "4 minutes, 47 seconds", with the units in the language of `locale`.
    public static func spoken(seconds: Int, locale: Locale = .interface) -> String {
        Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide).locale(locale))
    }
    public var timeUntilNextDisplayedSecond: TimeInterval { remaining - Double(remainingSeconds - 1) }
    /// How long the app waits before it ticks again after a tick, or nil if nothing comes due before something else
    /// ticks, such as resuming from the menu.
    ///
    /// A countdown that runs ticks with each second it shows, wherever it can be seen or heard: in the menu bar as
    /// `menuBarCountdown` chooses, on a visible break banner, in the open menu, and in what
    /// VoiceOver reads, which it can read at any moment. Otherwise, with the sloth in its place, a tick every second
    /// would only wake the Mac, so the app wakes for what changes instead: the break coming due, the countdown that
    /// `nearBreaks` brings in a minute before it, and the next working-hours boundary, as the end of the hours starts
    /// the countdown over. Other readers of the status item's label, such as Hover Text or Speak items under the
    /// pointer, then get the time left as of the last wake.
    ///
    /// Outside working hours the countdown stands still, but the open menu ticks every second all the same: a break
    /// can be started by hand then, unless a meeting or an app in front holds it, and each tick of the open menu reads
    /// the camera and microphone, so its break actions follow a call that starts or ends. A pause by hand, time away,
    /// or an observed app that holds breaks keeps them off regardless of the call.
    ///
    /// - Parameters:
    ///   - showsBreakBanner: Whether a break shows its remaining time on the banner.
    ///   - date: The moment the wall clock read for the tick, which working hours and a timed pause go by.
    ///   - nextWorkingHoursBoundary: As for `StatusText`. It's only read when the app can wake for it. A tick every
    ///     second already notices the hours begin or end.
    public func timeUntilNextTick(menuBarCountdown: MenuBarCountdown, menuIsOpen: Bool, voiceOverIsRunning: Bool,
                                  showsBreakBanner: Bool = true,
                                  at date: Date, nextWorkingHoursBoundary: @autoclosure () -> Date?) -> TimeInterval? {
        switch pauseReason {
        // A call can end without a device notification, so a due break rechecks every second. An ignored app, such as
        // dictation or Discord, can keep the microphone running after the meeting app stops recording, a headset's
        // output can keep it running after its input stops, and nothing observes the camera.
        case .meeting:
            return 1
        // Outside working hours a call can still disable the open menu's break actions.
        case .outsideWorkingHours where menuIsOpen && (activity == .active || activity == .meeting):
            return 1
        // Resuming from the menu ticks, and notifications report the end of each away state. The app in front is
        // observed too, so another app coming to the front ticks, and so does that app quitting, also when macOS
        // reports no quit. The app also wakes as working hours begin or end, and the end resets a countdown that's
        // paused by hand or held by an app in front. It wakes as well when a pause reaches its end.
        case .manual, .outsideWorkingHours, .unavailable, .appInFront:
            return [nextWorkingHoursBoundary(), pauseEnd].compactMap { $0?.timeIntervalSince(date) }.min()
        case nil:
            if (phase == .resting && showsBreakBanner) || menuIsOpen || voiceOverIsRunning
                || menuBarCountdown.isShown(for: self) {
                return timeUntilNextDisplayedSecond
            }
            let countdownComesIn = menuBarCountdown == .nearBreaks
                ? remaining - TimeInterval(MenuBarCountdown.nearBreaksLead) : nil
            return [remaining, countdownComesIn, nextWorkingHoursBoundary()?.timeIntervalSince(date)]
                .compactMap(\.self).min()
        }
    }
    /// What the Mac was doing as sampled for the last tick, or as a break was started by hand. A meeting or an app in
    /// front that holds breaks keeps a break from starting by hand, as `canStartBreak` says, also before one is due,
    /// and holds one that's due, as `pauseReason` says. A sample that doesn't read the camera and microphone reports
    /// no meeting, and the app reads them only when a break is due or the menu is open, so `.active` doesn't mean
    /// there's no call.
    private(set) var activity: ActivityState = .active
    public var pauseReason: PauseReason? {
        guard phase == .working else { return nil }
        if isManuallyPaused { return .manual }
        if outsideWorkingHours { return .outsideWorkingHours }
        return switch activity {
        case .active: nil
        case .meeting: remaining == 0 ? .meeting : nil
        case .appInFront(let name): remaining == 0 ? .appInFront(name) : nil
        case .unavailable: .unavailable
        }
    }

    /// Breaks can also start outside working hours, which only keep them from coming due.
    public var canStartBreak: Bool {
        phase == .working && !isManuallyPaused && activity == .active
    }

    /// Whether a tick at `now` would start a break unless a meeting or an app in front holds it, so the activity
    /// sampled for that tick decides the break. A break that one of them holds stays due. `continuousTime` is as for
    /// `tick`.
    public func isBreakDue(at now: TimeInterval, withinWorkingHours: Bool = true,
                           continuousTime: TimeInterval? = nil) -> Bool {
        // A trial tick on a copy can't drift from what `tick` does.
        var trial = self
        return trial.tick(at: now, activity: .active, withinWorkingHours: withinWorkingHours,
                          continuousTime: continuousTime) == .started
    }

    private var shortBreaksTaken = 0
    /// The break that's running. A long break keeps in `cycleEnd` the short breaks taken that it ends a cycle with:
    /// `shortBreaksBeforeLongBreak` as it starts, even for a long break taken early, or more if the count had gone
    /// past a lowered `shortBreaksBeforeLongBreak`. Snoozing it puts that count back. A long break loses it once long
    /// breaks are turned off, as turning them on again starts a new cycle, so snoozing it then leaves every short
    /// break of that cycle to come. A short break has none: snoozing one takes it off the count as it is then.
    private var activeBreak: (kind: BreakKind, duration: TimeInterval, cycleEnd: Int?)?
    private func length(of kind: BreakKind) -> TimeInterval { kind == .long ? longBreakDuration : breakDuration }
    private var remaining: TimeInterval
    private var lastTick: TimeInterval
    private var outsideWorkingHours = false
    /// When time away began, on the clock that `tick` measures it on. Nil while the Mac isn't away.
    private var awaySince: TimeInterval?

    public init(workDuration: TimeInterval, breakDuration: TimeInterval,
                longBreakDuration: TimeInterval = Self.defaultLongBreakDuration,
                shortBreaksBeforeLongBreak: Int = Self.defaultShortBreaksBeforeLongBreak,
                longBreaksEnabled: Bool = true, snoozeDuration: TimeInterval = Self.defaultSnoozeDuration,
                now: TimeInterval) {
        precondition(workDuration >= 1 && breakDuration >= 1 && longBreakDuration >= 1 && shortBreaksBeforeLongBreak >= 1
            && snoozeDuration >= 1)
        self.workDuration = workDuration
        self.breakDuration = breakDuration
        self.longBreakDuration = longBreakDuration
        self.shortBreaksBeforeLongBreak = shortBreaksBeforeLongBreak
        self.longBreaksEnabled = longBreaksEnabled
        self.snoozeDuration = snoozeDuration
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
                resetWorkCountdown()
            } else if pauseReason == nil {
                if !wasPaused { remaining = max(0, remaining - elapsed) }
                if remaining == 0 { start(kind ?? breakKind, at: now) }
            }
            return phase == .resting ? .started : nil
        case .resting:
            remaining -= elapsed
            guard remaining <= 0 || activity == .unavailable else { return nil }
            activeBreak = nil
            restart(at: now)
            return activity == .unavailable ? nil : .finished
        }
    }

    /// Between breaks, the work interval starts over at its full length, and a pause by hand ends. During a snooze,
    /// the snooze ends too, and the snoozed break is still next. During a break, the break starts over at its full
    /// length. A break that has run out by `now` is left for the next tick to finish, as it would have been without
    /// the restart, such as for a click that lands just before that tick.
    public mutating func restart(at now: TimeInterval) {
        guard phase == .working || breakLeft(at: now) > 0 else { return }
        remaining = activeBreak?.duration ?? workDuration
        isSnoozed = false
        isManuallyPaused = false
        pauseEnd = nil
        lastTick = now
    }

    /// Ends the break, and a fresh work interval starts at its full length. A break that has run out by `now` is left
    /// for the next tick to finish, as it would have been without the stop, such as for a click that lands just before
    /// that tick. Does nothing between breaks.
    ///
    /// Like snoozing, it reports no transition, as stopping a break plays no sound.
    public mutating func endBreak(at now: TimeInterval) {
        guard phase == .resting, breakLeft(at: now) > 0 else { return }
        activeBreak = nil
        restart(at: now)
    }

    /// Adds `seconds` to the countdown, or takes them from it if they're negative. Between breaks, the next break
    /// comes that much later or sooner. During a break, the break gets that much longer or shorter, its length
    /// included, so that the banner's tide still drains from full to empty, and restarting the break starts it over
    /// at its new length. Either way, the next break's kind and length stay as they were, and so does a snooze or a
    /// pause.
    ///
    /// Does nothing unless the countdown can move as `canMoveCountdown` says, at `now` rather than at the last tick.
    /// Returns whether it moved.
    @discardableResult
    public mutating func moveCountdown(by seconds: TimeInterval, at now: TimeInterval) -> Bool {
        guard canMoveCountdown(by: seconds, at: now) else { return false }
        switch phase {
        case .working:
            remaining = workLeft(at: now) + seconds
        case .resting:
            remaining = breakLeft(at: now) + seconds
            activeBreak?.duration += seconds
        }
        lastTick = max(lastTick, now)
        return true
    }

    /// Whether `moveCountdown` would move the countdown by `seconds`, as of the last tick, which is what the menu and
    /// the banner show. Taking time needs more than that much left, so that it never starts or ends a break: with
    /// 1:00 or less to go, a minute can only be added. Adding time goes no further than 99:59, the longest length that
    /// Settings takes, so the countdown never needs a third digit of minutes. During a break, that's as long as the
    /// break can get, since restarting it starts it over at its length.
    ///
    /// A paused work countdown moves either way, and waits at the new time. One that a meeting or an app in front
    /// holds at zero has nothing to take, but time can be added to it: it runs again, and the break comes due once more
    /// when it runs out. Time can't be added or taken while time away or the end of working hours start the work
    /// countdown over at each tick, nor once a break has run out, which the next tick finishes. A move of no time is
    /// no move.
    public func canMoveCountdown(by seconds: TimeInterval) -> Bool {
        canMoveCountdown(by: seconds, at: lastTick)
    }

    private func canMoveCountdown(by seconds: TimeInterval, at now: TimeInterval) -> Bool {
        guard seconds != 0 else { return false }
        let left: TimeInterval
        switch phase {
        case .working:
            guard activity != .unavailable, !outsideWorkingHours else { return false }
            left = workLeft(at: now)
        case .resting:
            left = breakLeft(at: now)
            guard left > 0 else { return false }
        }
        if seconds < 0 { return left + seconds > 0 }
        // A break's length is never less than what's left of it.
        return (activeBreak?.duration ?? left) + seconds <= TimeInterval(ScheduleLimits.longestSeconds)
    }

    /// What's left of the work countdown at `now`. It runs on from the last tick unless something holds it. A moment
    /// before the last tick counts as that tick.
    private func workLeft(at now: TimeInterval) -> TimeInterval {
        pauseReason == nil ? max(0, remaining - max(0, now - lastTick)) : remaining
    }

    /// Puts the break off: once `snoozeLength` has gone by, a break of the same kind starts at its full length. A
    /// `length`, of at least a second, snoozes it for that long instead, though no longer than the work interval
    /// either. Like stopping a break, it reports no transition, as a snooze plays no sound.
    ///
    /// During a break, it ends the break, and the one that comes is a new break, so the banner can pick another phrase
    /// for it. A break that has run out by `now` is left for the next tick to finish, as it would have been without the
    /// snooze, such as for a click that lands just before that tick.
    ///
    /// Between breaks, it puts off the break that's next before it starts, as an alarm can be snoozed before it rings,
    /// but only in the minute before that break, while the countdown runs down to it, as the menu offers it then (see
    /// `canSnooze`). The break comes once the snooze has gone by from `now`, rather than when the countdown would have
    /// run out. Nothing starts or ends, so no script runs. A snooze that isn't longer than that minute does nothing, as
    /// it might not put the break off, and a shorter one could bring it sooner. Any snooze does nothing at other times
    /// between breaks, such as while the countdown stands still or with the break further away. So no snooze does
    /// anything right after a break, such as for a click on the banner that lands just after it ends: the countdown is
    /// at the full work interval then, and no snooze is longer than the interval, so either the break is more than a
    /// minute away or no snooze is longer than a minute. The minute is as the last tick found it, so a click that lands
    /// after the countdown has run out, before the tick that would start the break, still puts off the break that
    /// hasn't started.
    ///
    /// The break isn't counted toward the cycle, so it's the same kind of break that comes next, also a long one that
    /// was taken while a short one was next, unless a change to `shortBreaksBeforeLongBreak` during the break or the
    /// snooze makes the other kind due. A break snoozed before it starts was never counted, so there's nothing to
    /// undo. While long breaks are off, the break that comes is short. Turning them on again, during the break or the
    /// snooze, starts a new cycle, so a short break comes then too.
    ///
    /// The countdown to it is the work countdown, so it's held as that is: by a pause, by a meeting or an app in front
    /// once it runs out, and it starts over at the full work interval after time away or at the end of working hours,
    /// with that kind of break still next. A snoozed long break is next like any other, so time away that counts as
    /// the long break (see `tick`) starts a new cycle instead.
    ///
    /// Outside working hours, as the last tick found them, there's no `snoozeLength`. A break that's running then
    /// isn't counted either, but no snooze starts: the work countdown is at its full length, which is what a click that
    /// lands just as the hours begin, before the tick that would find them, gets too. Between breaks, the countdown
    /// waits at its full length then, and isn't snoozed.
    public mutating func snoozeBreak(for length: TimeInterval? = nil, at now: TimeInterval) {
        // Not a number isn't at least a second either.
        precondition(length.map { $0 >= 1 } ?? true)
        let snooze = snoozeLength(for: length ?? snoozeDuration)
        guard let snoozed = activeBreak else {
            // A break that hasn't started was never counted, so there's no count to undo.
            guard isBreakNear, let snooze, Self.putsBreakOff(snooze) else { return }
            remaining = snooze
            lastTick = now
            isSnoozed = true
            return
        }
        guard breakLeft(at: now) > 0 else { return }
        activeBreak = nil
        // Starting the break counted it, so this undoes that. A long break started a new cycle, so the count goes back
        // to where the long break ended the one before, and raising `shortBreaksBeforeLongBreak` since then can make a
        // short break next. If long breaks were turned off during it, the count stays at 0: that started a new cycle.
        if longBreaksEnabled {
            shortBreaksTaken = snoozed.cycleEnd ?? max(0, shortBreaksTaken - 1)
        }
        remaining = snooze ?? workDuration
        lastTick = now
        isSnoozed = snooze != nil
    }

    /// A pause lasts until `end`, or until it's resumed if there's none. Pausing while already paused only changes
    /// when the pause ends.
    ///
    /// A countdown that runs stops where it is at `now`, so the time since the last tick counts toward it first: with
    /// the sloth in the countdown's place, that can be minutes, such as while the chooser for the pause's end is open.
    /// One that's held already, by a meeting or an app in front with its break due, by time away or outside working
    /// hours, stays where it is.
    public mutating func setManuallyPaused(_ paused: Bool, until end: Date? = nil, at now: TimeInterval) {
        guard phase == .working else { return }
        pauseEnd = paused ? end : nil
        guard paused != isManuallyPaused else { return }
        if paused { remaining = workLeft(at: now) }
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

    /// The end that the chooser for a pause's end starts at, when it opens at `date` on the wall clock. While
    /// reminders are paused until a moment that's still to come, it's that moment, so that choosing again changes the
    /// end only when someone changes the time, rather than cutting the pause short. Otherwise it's the next full hour.
    public func suggestedPauseEnd(at date: Date, in calendar: Calendar) -> Date {
        if let pauseEnd, date < pauseEnd { return pauseEnd }
        return calendar.dateInterval(of: .hour, for: date)?.end ?? date
    }

    /// The end of a pause chosen in the chooser that started at `suggested`. The chooser keeps the seconds it starts
    /// with, which the end of a pause that a link started can have, but doesn't show them. Left as it was, the time
    /// keeps that exact end. Changed, it ends the pause at the start of its minute, as the clock shows it: stepping
    /// 23:47:30 up a minute ends the pause at 23:48, not half a minute later.
    public static func pauseEnd(chosen: Date, suggested: Date, in calendar: Calendar) -> Date {
        if chosen == suggested { return suggested }
        return calendar.dateInterval(of: .minute, for: chosen)?.start ?? chosen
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
    /// sample reaches the deadline or ends the meeting that held a break. A meeting, an app in front that holds
    /// breaks, time away or a pause by hand still keeps the break from starting, and a long break doesn't start while
    /// long breaks are off.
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
        activeBreak = (kind, duration, kind == .long ? max(shortBreaksTaken, shortBreaksBeforeLongBreak) : nil)
        shortBreaksTaken = kind == .short && longBreaksEnabled ? shortBreaksTaken + 1 : 0
        remaining = duration
        lastTick = now
        isSnoozed = false
    }

    /// Starts the work interval over at its full length. A snooze that was running ends, and its break stays next.
    private mutating func resetWorkCountdown() {
        remaining = workDuration
        isSnoozed = false
    }

    public mutating func configure(
        workDuration: TimeInterval, breakDuration: TimeInterval,
        longBreakDuration: TimeInterval? = nil, shortBreaksBeforeLongBreak: Int? = nil,
        longBreaksEnabled: Bool? = nil, snoozeDuration: TimeInterval? = nil, at now: TimeInterval
    ) {
        let longDuration = longBreakDuration ?? self.longBreakDuration
        let shortCount = shortBreaksBeforeLongBreak ?? self.shortBreaksBeforeLongBreak
        let snoozeDuration = snoozeDuration ?? self.snoozeDuration
        precondition(workDuration >= 1 && breakDuration >= 1 && longDuration >= 1 && shortCount >= 1
            && snoozeDuration >= 1)
        let restartsWork = phase == .working && self.workDuration != workDuration
        self.workDuration = workDuration
        if restartsWork {
            resetWorkCountdown()
            lastTick = now
        }
        self.breakDuration = breakDuration
        self.longBreakDuration = longDuration
        self.shortBreaksBeforeLongBreak = shortCount
        self.longBreaksEnabled = longBreaksEnabled ?? self.longBreaksEnabled
        if !self.longBreaksEnabled {
            shortBreaksTaken = 0
            // Turning them on again starts a new cycle, so snoozing a long break that's running mustn't bring back the
            // one it ended.
            activeBreak?.cycleEnd = nil
        }
        // A snooze that's running keeps its length, as a break does.
        self.snoozeDuration = snoozeDuration
    }
}
