import Foundation

public enum ActivityState: Equatable, Sendable {
    case active
    case meeting
    /// The app of this name is in front, and it's one that holds breaks, as chosen in Settings. Like a meeting, it
    /// holds a break that's due and leaves the countdown and a break that's running alone.
    case appInFront(String)
    /// The app in front holds breaks only while in full screen. It can leave full screen without switching apps.
    case fullScreen(String)
    /// The app of this name is open, and it's one that holds breaks for as long as it is, as chosen in Settings. It can
    /// be open all day behind the app in use, so unlike one in front, it doesn't keep a break from starting by hand.
    case appOpen(String)
    case unavailable
}

public enum PauseReason: Equatable, Sendable {
    case manual, outsideWorkingHours, meeting, unavailable
    /// The app of this name is in front and holds a break that's due.
    case appInFront(String)
    /// The app of this name is open, in front or not, and holds a break that's due.
    case appOpen(String)
}

public enum BreakPhase: Equatable, Sendable {
    case working, resting
}

/// The history saves these raw values and scripts and shortcuts receive them, so they can't change.
public enum BreakKind: String, Sendable {
    case short = "short"
    case long = "long"

    /// The name of this kind of break in the language of `locale`, as the menu, the banner and Settings show it.
    public func title(in locale: Locale = .interface) -> String {
        self == .short ? String(bradipo: "Short break", locale: locale) : String(bradipo: "Long break", locale: locale)
    }
}

/// A change that `BreakTimer.tick` makes as time passes, rather than one the caller asks for.
public enum BreakTransition: Equatable, Sendable {
    /// A break came due and began, possibly after a meeting or an app held it, and the grace period after that.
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
    /// How long a break that a meeting held waits once nothing holds it, so that it doesn't start the moment a call
    /// ends. `appGracePeriod` is the same after an app in front, so that it doesn't start the moment a game leaves the
    /// front, and after an open app, so that it doesn't start the moment one quits. At 0, as until Settings turns one
    /// on, the break starts then.
    ///
    /// The countdown runs a grace period down to the break, like the end of a work interval, though for no longer than
    /// the work interval, so that the countdown in the menu bar keeps that width, as during a snooze. A meeting or an
    /// app that holds the break again meanwhile holds it at zero, and once neither does, the grace period after
    /// whichever held it last starts over. A sample that finds both reports the app if it's in front, so a call that's
    /// still on once the app leaves the front holds the break next, and the grace period after a meeting follows it.
    /// If the app is only open, the sample reports the call, and the app holds the break next if it's still open then.
    /// So the break starts only once a grace period has gone by without a hold, or once it's started by hand. A grace
    /// period that's running keeps its length when these change, as a snooze does.
    public private(set) var meetingGracePeriod: TimeInterval
    /// How long a break that an app held, in front or open, waits once nothing holds it, as `meetingGracePeriod` says.
    public private(set) var appGracePeriod: TimeInterval
    /// How long a break that's snoozed now stays away: the snooze length, but no longer than the work interval, so the
    /// countdown in the menu bar keeps the width of the work interval's.
    ///
    /// Nil outside working hours, as the last tick found them. A break can run then, if it was started by hand or was
    /// running as they ended. Snoozing it then starts no snooze: the work countdown waits at its full length, as it
    /// does outside working hours, and a break of its kind comes a full work interval after they begin.
    public var snoozeLength: TimeInterval? { snoozeLength(for: snoozeDuration) }
    /// How long a break that's snoozed for `length` stays away, which is as `snoozeLength` is for the length set.
    private func snoozeLength(for length: TimeInterval) -> TimeInterval? {
        outsideWorkingHours ? nil : Self.cappedDelay(length, workDuration: workDuration)
    }
    /// A snooze or grace period lasts at most one work interval, so its countdown fits in the same space in the
    /// menu bar. Settings shows this limit alongside the saved length when that length is longer.
    static func cappedDelay(_ length: TimeInterval, workDuration: TimeInterval) -> TimeInterval {
        min(length, workDuration)
    }
    /// The lengths that the snooze controls offer to snooze a break for, shortest first: `snoozeLength`, which the
    /// snooze buttons use, and the presets that are no longer than the work interval, which is as long as a snooze
    /// lasts. There's none outside working hours, where no snooze has a length, nor during a strict break, which can't
    /// be snoozed.
    public var snoozeChoices: [TimeInterval] {
        guard !isStrictBreak, let snoozeLength else { return [] }
        return Set(Self.snoozePresets.filter { $0 <= workDuration } + [snoozeLength]).sorted()
    }
    /// The lengths that the arrows beside the snooze buttons, on the banner and in the menu, list to snooze a break
    /// for, and that the banner's snooze button offers VoiceOver as actions, shortest first: `snoozeChoices` without
    /// `snoozeLength`, which the snooze buttons already snooze for.
    public var otherSnoozeLengths: [TimeInterval] { snoozeChoices.filter { $0 != snoozeLength } }
    /// Whether there's a length in `otherSnoozeLengths`, so that the arrows beside the snooze buttons show. A work
    /// interval shorter than every other preset leaves none, and neither does a strict break.
    public var hasSnoozeChoice: Bool { !otherSnoozeLengths.isEmpty }
    /// Whether the work countdown is running down to a break of the kind that was snoozed, which is next. A countdown
    /// that starts over, as after time away as long as a short break, ends the snooze, and so does a break that starts.
    public private(set) var isSnoozed = false
    /// Whether the breaks to come are strict: once one starts, it can't be stopped, snoozed or made shorter by hand,
    /// however it started. It can still be made longer, have the time added taken back, or start over, and time away
    /// still ends it. A break that's running stays as it started when this changes, so turning it off is no way out of
    /// a strict break.
    public var strictBreaks = false
    /// Whether the running break started as a strict one (see `strictBreaks`).
    private var isStrictBreak: Bool { activeBreak?.shortestDuration != nil }
    /// Whether the menu, the banner and links offer to stop the break, which they do during one that isn't strict.
    public var canStopBreak: Bool { phase == .resting && !isStrictBreak }
    /// Whether they offer to snooze it. A snooze ends the break too, so it's whenever they offer to stop it.
    public var canSnooze: Bool { canStopBreak }
    /// How the running break started, or nil between breaks, for the break history's recorder and `BreakByHand`.
    var runningBreakStart: BreakStart? { activeBreak?.start }
    /// How the last break ended, or nil until one has, for the break history's recorder and `BreakByHand`. Every way
    /// to end a break goes through `endActiveBreak(as:)`, which sets it, so the timer before and after a call tell how
    /// a break that the call ended did, which the phase alone can't tell: outside working hours, a snoozed break leaves
    /// no snooze, just as a stopped one doesn't.
    private(set) var lastBreakEnd: BreakEnd?
    /// The last time away that counted as the long break (see `tick`), or nil until there's been one, for the break
    /// history's recorder. Each one ends at a later moment than the one before, so the timer before and after a call
    /// tell whether the call counted one.
    private(set) var lastTimeAwayCountedAsLongBreak: TimeAway?
    /// Whether the Mac is away, as the last tick found it, for the break history's recorder, which records time away
    /// that counts as the long break only if it saw it begin.
    var isAway: Bool { awaySince != nil }
    public var remainingSeconds: Int { Int(ceil(remaining)) }
    public var formattedRemainingTime: String {
        Self.formatted(seconds: remainingSeconds, duration: activeBreak?.duration ?? workDuration)
    }
    /// How much of the running break is left at `now`, from 1 as the break starts to 0 as it ends. The banner's tide
    /// drains from there, and can read it between ticks too: `now` is a moment on the clock the timer is ticked by,
    /// and one before the last tick counts as that tick. It's 1 between breaks.
    public func fractionOfBreakLeft(at now: TimeInterval) -> Double {
        guard let duration = activeBreak?.duration else { return 1 }
        return min(1, max(0, breakLeft(at: now) / duration))
    }
    /// How much of the running break was left at the last tick, or at a move of the countdown since, such as by − or +.
    /// The countdown shows that time rounded up to a whole second. With Reduce Motion, the banner's tide stays there
    /// until the timer next changes. It's 1 between breaks.
    public var fractionOfBreakLeftAtLastTick: Double { fractionOfBreakLeft(at: lastTick) }
    /// What's left of the running break at `now`, which is 0 or less once it has run out. A moment before the last
    /// tick counts as that tick.
    private func breakLeft(at now: TimeInterval) -> TimeInterval { remaining - max(0, now - lastTick) }
    /// How long the running break's tide takes to drain from `now`: what's left of the break then, and 0 once it has
    /// run out. The banner moves the tide's edge for that long, from where `fractionOfBreakLeft(at:)` puts it, so it's
    /// empty as the break runs out. It's nil between breaks, when the tide stands still.
    public func timeUntilTideDrains(at now: TimeInterval) -> TimeInterval? {
        activeBreak == nil ? nil : max(0, breakLeft(at: now))
    }
    /// How long the banner asks Core Animation to wait between frames as it moves the running break's tide, so that
    /// the edge moves about a pixel each frame across a banner `pixels` wide, but no more often than 30 times a second.
    /// macOS may draw more or fewer. On a Retina display and a banner 341 points wide, it asks for 30 frames a second
    /// for a 20-second break and about 2 for a 5-minute one. It's nil between breaks, when the tide stands still.
    public func tideRedrawInterval(bannerWidthInPixels pixels: Double) -> TimeInterval? {
        activeBreak.map { max(1.0 / 30, $0.duration / max(1, pixels)) }
    }
    /// Also supplies the natural banner width between breaks.
    public var formattedBreakTime: String {
        if activeBreak != nil { return formattedRemainingTime }
        let duration = length(of: breakKind)
        return Self.formatted(seconds: Int(ceil(duration)), duration: duration)
    }

    /// The minutes take as many digits as those of `duration`, where the countdown starts, so that it keeps its width.
    static func formatted(seconds: Int, duration: TimeInterval) -> String {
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
    /// pointer, then get the time left as of the last wake. The grace period after a hold ticks with each second
    /// regardless, as it rechecks for a call or an app in full screen.
    ///
    /// With a `warning`, the app also wakes as it comes due, and then with each second, both for the time that the
    /// notice shows and, while a call or an app in full screen keeps the notice off the screen, to recheck for it.
    ///
    /// Outside working hours the countdown stands still, but the open menu ticks every second all the same: a break
    /// can be started by hand then, so its actions follow a call starting or ending or an app entering or leaving
    /// full screen. A pause by hand, time away, or an observed app that holds breaks keeps them off regardless.
    ///
    /// - Parameters:
    ///   - showsBreakBanner: Whether a break shows its remaining time on the banner.
    ///   - warning: The warning of the next break, if it's on.
    ///   - date: The moment the wall clock read for the tick, which working hours and a timed pause go by.
    ///   - nextWorkingHoursBoundary: As for `StatusText`. It's only read when the app can wake for it. A tick every
    ///     second already notices the hours begin or end.
    public func timeUntilNextTick(menuBarCountdown: MenuBarCountdown, menuIsOpen: Bool, voiceOverIsRunning: Bool,
                                  showsBreakBanner: Bool = true, warning: BreakWarning = .off,
                                  at date: Date, nextWorkingHoursBoundary: @autoclosure () -> Date?) -> TimeInterval? {
        switch pauseReason {
        case .manual, .unavailable: break
        case .outsideWorkingHours where !menuIsOpen: break
        case .meeting, .appInFront, .appOpen, .outsideWorkingHours:
            // A call or full screen can end without an app switch. Recheck every second for a due break and for
            // the open menu's break actions outside working hours. Listening for the microphone to stop would miss
            // calls that use only the camera, or end while an ignored app keeps the microphone running.
            switch activity {
            case .active, .meeting, .fullScreen: return 1
            // Apps are observed as they open and quit, so nothing needs a recheck to release the break. The open menu
            // does, as a call that starts greys out its break actions, which an open app leaves alone.
            case .appOpen: if menuIsOpen { return 1 }
            case .unavailable, .appInFront: break
            }
        case nil:
            // A call that comes back during the grace period holds the break again, and only a tick notices one.
            // Sleeping until the grace period ends, the app would miss a call that also ends again meanwhile, and the
            // break would start less than the grace period after it. So the grace period rechecks every second too, at
            // each second the countdown shows, which also wakes the app as it ends.
            if (phase == .resting && showsBreakBanner) || menuIsOpen || voiceOverIsRunning
                || menuBarCountdown.isShown(for: self) || isInGracePeriod || warning.isDue(for: self) {
                return timeUntilNextDisplayedSecond
            }
            let countdownComesIn = menuBarCountdown == .nearBreaks
                ? remaining - TimeInterval(MenuBarCountdown.nearBreaksLead) : nil
            // During a break, what's left of it says nothing of the next one.
            let warningComesIn = warning.lead > 0 && phase == .working ? remaining - TimeInterval(warning.lead) : nil
            return [remaining, countdownComesIn, warningComesIn, nextWorkingHoursBoundary()?.timeIntervalSince(date)]
                .compactMap(\.self).min()
        }
        // Resuming from the menu ticks, and notifications report the end of each away state. An app chosen to hold
        // breaks is observed too, so switching apps, opening one or quitting ticks. The app also wakes for a
        // working-hours boundary, which can reset a paused countdown, or when a pause reaches its end.
        return [nextWorkingHoursBoundary(), pauseEnd].compactMap { $0?.timeIntervalSince(date) }.min()
    }
    /// What the Mac was doing as sampled for the last tick, or as a break was started by hand. A meeting or an app in
    /// front that holds breaks keeps a break from starting by hand, as `canStartBreak` says, also before one is due,
    /// and holds one that's due, as `pauseReason` says. An app that's only open just holds one that's due. A tick
    /// checks for meetings and full screen only when a break or its warning is due or the menu is open, so neither
    /// `.active` nor `.appOpen` rules them out.
    private(set) var activity: ActivityState = .active
    public var pauseReason: PauseReason? {
        guard phase == .working else { return nil }
        if isManuallyPaused { return .manual }
        if outsideWorkingHours { return .outsideWorkingHours }
        return switch activity {
        case .active: nil
        case .meeting: remaining == 0 ? .meeting : nil
        case .appInFront(let name), .fullScreen(let name): remaining == 0 ? .appInFront(name) : nil
        case .appOpen(let name): remaining == 0 ? .appOpen(name) : nil
        case .unavailable: .unavailable
        }
    }

    /// Whether a break can start by hand. It can also outside working hours and while an app that holds breaks is open
    /// without being in front, as either only keeps breaks from coming due.
    public var canStartBreak: Bool {
        guard phase == .working, !isManuallyPaused else { return false }
        return switch activity {
        case .active, .appOpen: true
        case .meeting, .appInFront, .fullScreen, .unavailable: false
        }
    }

    /// Whether a tick at `now` would start a break unless a meeting or an app holds it, so the activity
    /// sampled for that tick decides the break. A break that one of them holds stays due, and so does one that waits
    /// out the grace period after a hold, which one of them would hold again. `continuousTime` is as for `tick`.
    public func isBreakDue(at now: TimeInterval, withinWorkingHours: Bool = true,
                           continuousTime: TimeInterval? = nil) -> Bool {
        // A trial tick on a copy can't drift from what `tick` does.
        var trial = self
        let transition = trial.tick(at: now, activity: .active, withinWorkingHours: withinWorkingHours,
                                    continuousTime: continuousTime)
        return transition == .started || (trial.isInGracePeriod && !trial.isManuallyPaused)
    }

    private var shortBreaksTaken = 0
    /// The break that's running. A long break keeps in `cycleEnd` the short breaks taken that it ends a cycle with:
    /// `shortBreaksBeforeLongBreak` as it starts, even for a long break taken early, or more if the count had gone
    /// past a lowered `shortBreaksBeforeLongBreak`. Snoozing it puts that count back. A long break loses it once long
    /// breaks are turned off, as turning them on again starts a new cycle, so snoozing it then leaves every short
    /// break of that cycle to come. A short break has none: snoozing one takes it off the count as it is then.
    /// `start` is how the break started. `shortestDuration` is the length that a strict break started with, which
    /// `duration` never goes below, or nil if `strictBreaks` was off as the break started. A break ends only through
    /// `endActiveBreak(as:)`, which notes how.
    private var activeBreak: (kind: BreakKind, duration: TimeInterval, cycleEnd: Int?, start: BreakStart,
                              shortestDuration: TimeInterval?)?
    private func length(of kind: BreakKind) -> TimeInterval { kind == .long ? longBreakDuration : breakDuration }
    private var remaining: TimeInterval
    private var lastTick: TimeInterval
    private var outsideWorkingHours = false
    /// When time away began, on the clock that `tick` measures it on. Nil while the Mac isn't away.
    private var awaySince: TimeInterval?
    /// Whether the countdown runs down a grace period once neither a meeting nor an app holds the break.
    /// A break that one of them holds needs no flag, as its countdown sits at zero. False from when the break starts,
    /// or the work countdown starts over or is moved.
    private var isInGracePeriod = false
    /// What can hold a break that's due, which decides the grace period that the break waits out once nothing does.
    private enum Hold { case meeting, app }
    /// What held the break at zero at the last tick that found it held, or the chosen app that a late tick for the
    /// deadline finds held it (see `tick`). When a break at zero waits out a grace period while it's nil, as nothing is
    /// known to have held the break, it waits out the longer one. The ticks while reminders are paused by hand leave it
    /// as it was: they read the camera and microphone only while the menu is open, so a call they miss can't change
    /// which grace period follows. A pause by hand during a grace period leaves it too, even one that stops the
    /// countdown at zero, as the grace period belongs to the hold that started it. A pause by hand that stops any other
    /// work countdown that runs, which can stop it at zero, sets it to the chosen app if the countdown ran out with
    /// one, as a late tick for the deadline would, or else to nil, as nothing is known to have held the break. Time
    /// away stops the countdown as a pause by hand does.
    private var lastHold: Hold?

    public init(workDuration: TimeInterval, breakDuration: TimeInterval,
                longBreakDuration: TimeInterval = Self.defaultLongBreakDuration,
                shortBreaksBeforeLongBreak: Int = Self.defaultShortBreaksBeforeLongBreak,
                longBreaksEnabled: Bool = true, snoozeDuration: TimeInterval = Self.defaultSnoozeDuration,
                meetingGracePeriod: TimeInterval = 0, appGracePeriod: TimeInterval = 0, now: TimeInterval) {
        self.workDuration = workDuration
        self.breakDuration = breakDuration
        self.longBreakDuration = longBreakDuration
        self.shortBreaksBeforeLongBreak = shortBreaksBeforeLongBreak
        self.longBreaksEnabled = longBreaksEnabled
        self.snoozeDuration = snoozeDuration
        self.meetingGracePeriod = meetingGracePeriod
        self.appGracePeriod = appGracePeriod
        remaining = workDuration
        lastTick = now
        checkSchedule()
    }

    private func checkSchedule() {
        precondition(workDuration >= 1 && breakDuration >= 1 && longBreakDuration >= 1 && shortBreaksBeforeLongBreak >= 1
            && snoozeDuration >= 1 && meetingGracePeriod >= 0 && appGracePeriod >= 0)
    }

    /// Supply monotonic timestamps and sample the environment before deciding a break is due.
    ///
    /// A break that comes due while a meeting or an app holds it waits until neither does, and then for the
    /// grace period after whichever held it last: `meetingGracePeriod` or `appGracePeriod`.
    ///
    /// Outside working hours no break comes due, and the work interval waits at its full length, so a fresh one
    /// starts when they begin. A break that's running when they end still finishes.
    ///
    /// Time away stops the work countdown, and ends a break that's running without finishing it. If the long break is
    /// next when the Mac is back, and the time away lasted at least the long break's length, it counts as the long
    /// break and starts a new cycle. The work interval starts over then, and also after time away of at least the short
    /// break's length, whichever break is next. Anything shorter isn't a rest, so the countdown goes on from where it
    /// stopped: otherwise locking the screen for a few seconds more often than breaks come would keep them all from
    /// coming. Each time away is measured by itself, on `continuousTime`, a clock that, unlike `now`'s, keeps counting
    /// while the Mac sleeps, or on `now` without it. Pass `continuousTime` on every call or on none: time away that
    /// starts on one clock and ends on the other would be measured wrongly.
    @discardableResult
    public mutating func tick(at now: TimeInterval, activity newActivity: ActivityState,
                              withinWorkingHours: Bool = true,
                              continuousTime: TimeInterval? = nil) -> BreakTransition? {
        tick(at: now, activity: newActivity, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime,
             byHand: false, starting: nil)
    }

    /// Starts a break if the work interval runs out. One started `byHand` is of `kind`, so a break taken by hand can
    /// win over the scheduled one. Without a `kind`, it starts the scheduled one.
    private mutating func tick(at now: TimeInterval, activity newActivity: ActivityState, withinWorkingHours: Bool,
                               continuousTime: TimeInterval?, byHand: Bool,
                               starting kind: BreakKind?) -> BreakTransition? {
        // Time away stops the countdown first, as the last tick's sample and time tell where it is now.
        if newActivity == .unavailable && phase == .working { stopWorkCountdown(at: now) }
        let wasPaused = pauseReason != nil
        // Read before this tick's sample and time replace the last tick's.
        let appHeldTheBreak = chosenAppHeldTheBreak(at: now)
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
            let countsAsLongBreak = breakKind == .long && awayClock - start >= longBreakDuration
            if countsAsLongBreak {
                shortBreaksTaken = 0
                lastTimeAwayCountedAsLongBreak = TimeAway(start: start, end: awayClock)
            }
            // Settings can make the long break shorter than the short one. Time away that counts as it is a rest too.
            if countsAsLongBreak || awayClock - start >= breakDuration { resetWorkCountdown() }
        }

        switch phase {
        case .working:
            if outsideWorkingHours {
                resetWorkCountdown()
            } else if !isManuallyPaused && activity != .unavailable {
                // A break that waits out its grace period was due already, so a meeting or an app holds it again at
                // once.
                if activity != .active && isInGracePeriod {
                    remaining = 0
                    isInGracePeriod = false
                }
                if pauseReason == nil {
                    // A pause by hand made past the deadline, or past the end of a grace period, before the tick for
                    // it, leaves the countdown at zero too, so once resumed the break waits out the grace period that
                    // `lastHold` picks. So does time away that begins then, once the Mac is back.
                    var wasHeld = remaining == 0
                    if !wasPaused {
                        // The tick for the deadline can fire late, and leaving or quitting an app that holds breaks
                        // ticks at once, so a tick after the deadline, rather than at it, can be the first to find the
                        // app gone. It was in front or open until then, so it held the break. A call or full screen, on
                        // the other hand, can end long before without a tick.
                        if appHeldTheBreak && activity == .active {
                            wasHeld = true
                            lastHold = .app
                        }
                        remaining = max(0, remaining - elapsed)
                    }
                    let gracePeriod = switch lastHold {
                    case .meeting: meetingGracePeriod
                    case .app: appGracePeriod
                    case nil: max(meetingGracePeriod, appGracePeriod)
                    }
                    if wasHeld && gracePeriod > 0 {
                        remaining = Self.cappedDelay(gracePeriod, workDuration: workDuration)
                        isInGracePeriod = true
                    }
                    if remaining == 0 { start(kind ?? breakKind, byHand: byHand, at: now) }
                }
                // What holds the break decides the grace period that follows once nothing does.
                switch pauseReason {
                case .meeting: lastHold = .meeting
                case .appInFront, .appOpen: lastHold = .app
                default: break
                }
            }
            return phase == .resting ? .started : nil
        case .resting:
            remaining -= elapsed
            guard remaining <= 0 || activity == .unavailable else { return nil }
            endActiveBreak(as: activity == .unavailable ? .timeAway : .ranFullLength)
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
        isInGracePeriod = false
        isManuallyPaused = false
        pauseEnd = nil
        lastTick = now
    }

    /// Ends the break, and a fresh work interval starts at its full length. A break that has run out by `now` is left
    /// for the next tick to finish, as it would have been without the stop, such as for a click that lands just before
    /// that tick. Does nothing between breaks, nor during a strict break.
    ///
    /// Like snoozing, it reports no transition, as stopping a break plays no sound.
    public mutating func endBreak(at now: TimeInterval) {
        guard canStopBreak, breakLeft(at: now) > 0 else { return }
        endActiveBreak(as: .stopped)
        restart(at: now)
    }

    /// Adds `seconds` to the countdown, or takes them from it if they're negative. Between breaks, the next break
    /// comes that much later or sooner. During a break, the break gets that much longer or shorter, its length
    /// included, so that the banner's tide still drains from full to empty, and restarting the break starts it over
    /// at its new length. Either way, the next break's kind and length stay as they were, and so does a snooze or a
    /// pause. A grace period after a hold that's moved runs on as any other countdown: the break comes due as it runs
    /// out, and only then can a meeting or an app hold it.
    ///
    /// Does nothing unless the countdown can move as `canMoveCountdown` says, at `now` rather than at the last tick.
    /// Returns whether it moved.
    @discardableResult
    public mutating func moveCountdown(by seconds: TimeInterval, at now: TimeInterval) -> Bool {
        guard canMoveCountdown(by: seconds, at: now) else { return false }
        switch phase {
        case .working:
            remaining = workLeft(at: now) + seconds
            isInGracePeriod = false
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
    /// A paused work countdown moves either way, and waits at the new time. One that a meeting or an app
    /// holds at zero has nothing to take, but time can be added to it: it runs again, and the break comes due once more
    /// when it runs out. Time can't be added or taken outside working hours, when each tick starts the work countdown
    /// over, nor during time away, which can start it over once the Mac is back, nor once a break has run out, which
    /// the next tick finishes. A strict break gives back only time that was added to it: it never gets shorter than it
    /// started. A move of no time is no move.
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
        if seconds < 0 {
            if let activeBreak, let shortest = activeBreak.shortestDuration, activeBreak.duration + seconds < shortest {
                return false
            }
            return left + seconds > 0
        }
        // A break's length is never less than what's left of it.
        return (activeBreak?.duration ?? left) + seconds <= TimeInterval(ScheduleLimits.longestSeconds)
    }

    /// What's left of the work countdown at `now`. It runs on from the last tick unless something holds it. A moment
    /// before the last tick counts as that tick.
    private func workLeft(at now: TimeInterval) -> TimeInterval {
        pauseReason == nil ? max(0, remaining - max(0, now - lastTick)) : remaining
    }

    /// Whether the chosen app that the last tick found, in front or open, held the break by `now`: whether the
    /// countdown ran out before `now`. Leaving or quitting a chosen app ticks at once, so it still held breaks then. It
    /// means something only for a work countdown that runs, so callers check `pauseReason` first. On a tick, a
    /// countdown that runs out right at `now` is for the sample at `now` to decide. A pause has no sample, and time
    /// away's doesn't tell which app is in front or open, so for either nothing is known to have held it.
    private func chosenAppHeldTheBreak(at now: TimeInterval) -> Bool {
        switch activity {
        case .appInFront, .appOpen: remaining < now - lastTick
        case .active, .meeting, .fullScreen, .unavailable: false
        }
    }

    /// Ends the break, and once `snoozeLength` has gone by, a break of the same kind starts at its full length. A
    /// `length`, of at least a second, snoozes it for that long instead, though no longer than the work interval
    /// either. It's a new break, so the banner can pick another phrase for it. A break that has run out by `now` is
    /// left for the next tick to finish, as it would have been without the snooze, such as for a click that lands just
    /// before that tick. Does nothing between breaks, nor during a strict break.
    ///
    /// The break isn't counted toward the cycle, so it's the same kind of break that comes next, also a long one that
    /// was taken while a short one was next, unless a change to `shortBreaksBeforeLongBreak` during the break or the
    /// snooze makes the other kind due. While long breaks are off, the break that comes is short. Turning them on
    /// again, during the break or the snooze, starts a new cycle, so a short break comes then too.
    ///
    /// The countdown to it is the work countdown, so it's held as that is: by a pause, by time away, by a meeting or an
    /// app once it runs out, and it starts over at the full work interval after time away as long as a short
    /// break or at the end of working hours, with that kind of break still next. A snoozed long break is next like any
    /// other, so time away that counts as the long break (see `tick`) starts a new cycle instead. Like stopping a
    /// break, it reports no transition, as a snooze plays no sound.
    ///
    /// Outside working hours, as the last tick found them, there's no `snoozeLength`. The break isn't counted then
    /// either, but no snooze starts: the work countdown is at its full length, which is what a click that lands just
    /// as the hours begin, before the tick that would find them, gets too.
    public mutating func snoozeBreak(for length: TimeInterval? = nil, at now: TimeInterval) {
        // Not a number isn't at least a second either.
        precondition(length.map { $0 >= 1 } ?? true)
        guard canSnooze, let snoozed = activeBreak, breakLeft(at: now) > 0 else { return }
        let snooze = snoozeLength(for: length ?? snoozeDuration)
        endActiveBreak(as: .snoozed)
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
    /// One that's held already, by a meeting or an app with its break due, by time away or outside working
    /// hours, stays where it is.
    public mutating func setManuallyPaused(_ paused: Bool, until end: Date? = nil, at now: TimeInterval) {
        guard phase == .working else { return }
        pauseEnd = paused ? end : nil
        guard paused != isManuallyPaused else { return }
        if paused { stopWorkCountdown(at: now) }
        isManuallyPaused = paused
        lastTick = now
    }

    /// Stops the work countdown where it is at `now`, for a pause by hand or time away. One that's held already stays
    /// where it is.
    private mutating func stopWorkCountdown(at now: TimeInterval) {
        // A countdown that's held, or that runs down a grace period, keeps its hold. Otherwise stopping it sets it as
        // `lastHold` says.
        if pauseReason == nil && !isInGracePeriod {
            lastHold = chosenAppHeldTheBreak(at: now) ? .app : nil
        }
        remaining = workLeft(at: now)
    }

    /// Pauses reminders by hand, as the menu's pause choices and the `pause` link ask: until `end`, or until they're
    /// resumed if it's nil. During a break, which the timer holds no pause for, it snoozes the break first, as
    /// `snoozeBreak(for:at:)` does, and then pauses, as the menu's snooze and pause buttons would one after the
    /// other.
    ///
    /// A break that has run out by `now` is left for the next tick to finish, as for a snooze, and then nothing is
    /// paused. Nor is anything during a strict break, which can't be snoozed.
    public mutating func pause(until end: Date?, at now: TimeInterval) {
        snoozeBreak(at: now)
        setManuallyPaused(true, until: end, at: now)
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
    /// breaks, time away or a pause by hand still keeps the break from starting, as `canStartBreak` says, and a long
    /// break doesn't start while long breaks are off.
    ///
    /// Unlike a tick, it reports no transition, as a break started by hand plays no sound. `continuousTime` is as
    /// for `tick`.
    public mutating func startBreak(_ kind: BreakKind? = nil, at now: TimeInterval, activity newActivity: ActivityState,
                                    withinWorkingHours: Bool = true, continuousTime: TimeInterval? = nil) {
        // Ticking here could end the break without reporting the finish that the regular tick plays a sound for.
        guard phase == .working else { return }
        if kind == .long && !longBreaksEnabled {
            // The sample still counts, so at the deadline the scheduled break starts as it would on any tick. The
            // request is turned down, so that break came due rather than being started by hand.
            tick(at: now, activity: newActivity, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime)
            return
        }
        // Unless the sample's own tick started it, start it now. Either way it's the kind asked for, started by hand.
        if tick(at: now, activity: newActivity, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime,
                byHand: true, starting: kind) != .started {
            start(kind ?? breakKind, byHand: true, at: now)
        }
    }

    /// A break that isn't started by hand came due, or came back after a snooze if one was running.
    private mutating func start(_ kind: BreakKind, byHand: Bool, at now: TimeInterval) {
        // An app that's only open holds a break that comes due, and not one started by hand.
        guard canStartBreak, byHand || activity == .active else { return }
        let duration = length(of: kind)
        let start: BreakStart = byHand ? .byHand : isSnoozed ? .afterSnooze : .due
        activeBreak = (kind, duration, kind == .long ? max(shortBreaksTaken, shortBreaksBeforeLongBreak) : nil, start,
                       strictBreaks ? duration : nil)
        shortBreaksTaken = kind == .short && longBreaksEnabled ? shortBreaksTaken + 1 : 0
        remaining = duration
        lastTick = now
        isSnoozed = false
        isInGracePeriod = false
    }

    /// Ends the running break and notes `end`, how it ended, for the break history, as one step, so that no way to
    /// end a break can leave `lastBreakEnd` telling of the break before.
    private mutating func endActiveBreak(as end: BreakEnd) {
        activeBreak = nil
        lastBreakEnd = end
    }

    /// Starts the work interval over at its full length. A snooze that was running ends, and its break stays next. A
    /// break that was due is no longer, so neither a hold nor a grace period is left.
    private mutating func resetWorkCountdown() {
        remaining = workDuration
        isSnoozed = false
        isInGracePeriod = false
    }

    public mutating func configure(
        workDuration: TimeInterval, breakDuration: TimeInterval,
        longBreakDuration: TimeInterval? = nil, shortBreaksBeforeLongBreak: Int? = nil,
        longBreaksEnabled: Bool? = nil, snoozeDuration: TimeInterval? = nil,
        meetingGracePeriod: TimeInterval? = nil, appGracePeriod: TimeInterval? = nil, at now: TimeInterval
    ) {
        let restartsWork = phase == .working && self.workDuration != workDuration
        self.workDuration = workDuration
        self.breakDuration = breakDuration
        self.longBreakDuration = longBreakDuration ?? self.longBreakDuration
        self.shortBreaksBeforeLongBreak = shortBreaksBeforeLongBreak ?? self.shortBreaksBeforeLongBreak
        self.longBreaksEnabled = longBreaksEnabled ?? self.longBreaksEnabled
        // A snooze that's running keeps its length, as a break does, and so does a grace period.
        self.snoozeDuration = snoozeDuration ?? self.snoozeDuration
        self.meetingGracePeriod = meetingGracePeriod ?? self.meetingGracePeriod
        self.appGracePeriod = appGracePeriod ?? self.appGracePeriod
        checkSchedule()

        if restartsWork {
            resetWorkCountdown()
            lastTick = now
        }
        if !self.longBreaksEnabled {
            shortBreaksTaken = 0
            // Turning them on again starts a new cycle, so snoozing a long break that's running mustn't bring back the
            // one it ended.
            activeBreak?.cycleEnd = nil
        }
    }
}
