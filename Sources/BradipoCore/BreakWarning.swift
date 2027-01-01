import Foundation

/// The warning of a break that's about to start: a notice that counts down to it for the last seconds before it.
///
/// Whether it shows follows from the timer alone, and nothing notes that it has. Whatever brings the countdown within
/// the lead brings the notice up, such as −, a short snooze or a grace period. Whatever takes the countdown out of it
/// or stops it takes the notice down, such as +, a restart, a pause or time away. The break never waits for it.
public struct BreakWarning: Equatable, Sendable {
    public static let off = Self(lead: 0)
    /// How many seconds before a break the notice comes up, which then reads that length. At 0 it never does. With a
    /// work interval or a snooze no longer than this, it's up from the start of the countdown.
    public let lead: Int

    public init(lead: Int) {
        self.lead = lead
    }

    /// Whether the countdown of `timer` runs within the lead, so that only a meeting or an app in front can keep the
    /// notice off the screen. Either can end without a notification, so the app rechecks every second meanwhile (see
    /// `BreakTimer.timeUntilNextTick`).
    func isDue(for timer: BreakTimer) -> Bool {
        lead > 0 && timer.phase == .working && timer.pauseReason == nil && timer.remainingSeconds <= lead
    }

    /// Whether a tick of `timer` at `now` would bring up the notice or keep it up, unless a meeting or an app in front
    /// would hold the break, so the activity sampled for that tick decides it. The arguments are as for
    /// `BreakTimer.isBreakDue`, which this is for the time before the break is due.
    public func isDue(for timer: BreakTimer, at now: TimeInterval, withinWorkingHours: Bool = true,
                      continuousTime: TimeInterval? = nil) -> Bool {
        guard lead > 0 else { return false }
        // A trial tick on a copy can't drift from what `tick` does.
        var trial = timer
        trial.tick(at: now, activity: .active, withinWorkingHours: withinWorkingHours, continuousTime: continuousTime)
        return isDue(for: trial)
    }

    /// Whether the warning is due as soon as a work interval of `workDuration` starts. It's for the launch, which
    /// samples the activity before it starts the countdown.
    public func isDue(fromStartOf workDuration: TimeInterval) -> Bool {
        lead > 0 && TimeInterval(lead) >= workDuration
    }

    /// Whether the notice shows. A meeting or an app in front that would hold the break keeps it off the screen, as it
    /// would count down to a break that doesn't come then, in the middle of a call or a game.
    public func isShown(for timer: BreakTimer) -> Bool {
        isDue(for: timer) && timer.activity == .active
    }

    /// What the notice says, such as "Short break in 0:30", in the language of `locale`.
    public func text(for timer: BreakTimer, in locale: Locale = .interface) -> String {
        let time = BreakTimer.formatted(seconds: timer.remainingSeconds, duration: TimeInterval(lead))
        return timer.breakKind == .short ? String(bradipo: "Short break in \(time)", locale: locale)
            : String(bradipo: "Long break in \(time)", locale: locale)
    }
}
