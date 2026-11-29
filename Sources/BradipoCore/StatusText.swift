import Foundation

/// The words that go with the countdown in the menu bar, for the state of its timer: the countdown's tooltip and what
/// VoiceOver reads for it, and, in its menu, the break actions, the snooze actions and the line at the top.
public struct StatusText: Sendable {
    /// The line at the top of the menu: what holds the countdown, such as "Reminders paused until 15:30" or
    /// "Short break due · Camera in use", or else the time left, such as "Work interval · 4:47 left" or
    /// "Short break · 0:12 left", unless the menu bar always shows the countdown. Nil while the menu has no such line.
    ///
    /// Whether the time left is there follows the choice, not what the menu bar shows at the moment. With
    /// `nearBreaks`, the countdown comes and goes while the menu can be open, and a line that went with it would move
    /// the menu's items under the pointer.
    public let statusLine: String?
    /// The countdown's tooltip, such as "bradipo · Work interval", "bradipo · Short break snoozed" or
    /// "bradipo · Reminders paused until 15:30".
    public let toolTip: String
    /// What VoiceOver reads for the countdown, such as "bradipo, Work interval, 4 minutes, 47 seconds remaining".
    ///
    /// While something holds the countdown, its reason is what matters. The time it holds would read as how long that
    /// lasts, as in "until 15:30, 12 minutes remaining", and outside working hours, during a meeting or while an app
    /// in front holds a break it's only the full interval or zero.
    public let accessibilityLabel: String
    /// "Take a Short Break" or "Take a Long Break", whichever is next, or "Stop Short Break" or "Stop Long Break"
    /// during one.
    public let breakActionTitle: String
    /// Where the break action stands in the cycle of short breaks before a long one, such as "2 short breaks until the
    /// long break", "Long break next" during the last of them, "Starts a new cycle" while the long break is next, or
    /// "Next cycle · 3 short breaks" during it. While long breaks are off, there's no cycle to count, so it's nil
    /// unless a meeting or an app in front holds the break action. The item then gains this line as a call starts or an
    /// app that holds breaks comes to the front, and loses it as that ends.
    ///
    /// While a meeting or an app in front keeps a break from starting by hand, it says what does instead, such as
    /// "Discord is using the mic", "Camera in use" or "Factorio is in front". The item is greyed out then, also before
    /// a break is due or outside working hours, when the line at the top doesn't say why.
    public let breakActionSubtitle: String?
    /// What the item that takes a long break while a short one is next says under its title: "Starts a new cycle", or
    /// what keeps it from starting one, as for `breakActionSubtitle`.
    public let longBreakActionSubtitle: String
    /// "Snooze Short Break" or "Snooze Long Break", for the item that snoozes the break that's running. The menu shows
    /// it only during a break.
    public let snoozeActionTitle: String
    /// When a break of the kind that's snoozed comes, such as "Back in 2 min". Outside working hours it waits for
    /// them, which the subtitle says instead.
    public let snoozeActionSubtitle: String
    /// "Snooze Short Break For" or "Snooze Long Break For", for the item whose submenu lists the lengths to snooze the
    /// break that's running for. The menu shows it only during a break, and only while there's a choice of lengths.
    public let snoozeChoicesTitle: String

    /// - Parameters:
    ///   - menuBarCountdown: When the menu bar shows the countdown, as chosen in Settings.
    ///   - meetingCause: What made the last sample a meeting, which the text names while a meeting holds a due break or
    ///     keeps one from starting by hand.
    ///   - nextWorkingHoursBoundary: The next moment at which working hours begin or end, if there is one. Outside
    ///     them, it's when reminders are back. It's only read then, as finding it goes through two weeks of working
    ///     hours.
    ///   - date: The moment the wall clock reads, from which the text says when a pause ends or reminders are back.
    ///   - calendar: Days and times are in its time zone and its calendar.
    ///   - locale: The language and conventions of the weekday, the date and the time, and of the time left that
    ///     VoiceOver reads.
    public init(for timer: BreakTimer, menuBarCountdown: MenuBarCountdown, meetingCause: MeetingCause?,
                nextWorkingHoursBoundary: @autoclosure () -> Date?, at date: Date, in calendar: Calendar,
                locale: Locale = .interface) {
        // The meeting or the app in front that holds breaks, if the last sample found one.
        let activityStatus = Self.activityDescription(timer.activity, meetingCause: meetingCause)
        // What holds the countdown, if anything does.
        let pauseStatus: String? = switch timer.pauseReason {
        case .manual: Self.pauseDescription(until: timer.pauseEnd, from: date, in: calendar, locale: locale)
        case .outsideWorkingHours: Self.outsideWorkingHoursDescription(back: nextWorkingHoursBoundary(), from: date,
                                                                       in: calendar, locale: locale)
        // The timer's activity is what holds the due break.
        case .meeting, .appInFront: activityStatus.map { "\(timer.breakKind.title) due · \($0)" }
        case .unavailable: "Paused · Mac is away"
        case nil: nil
        }
        // What holds the countdown, or else the break that's running, or the work interval, which can be counting
        // down to a snoozed break.
        let interval = timer.isSnoozed ? "\(timer.breakKind.title) snoozed" : "Work interval"
        let description = pauseStatus ?? (timer.phase == .resting ? timer.breakKind.title : interval)
        if pauseStatus == nil, menuBarCountdown != .always {
            // The menu bar pads the minutes, as in "04:47", to keep the countdown's width. A line of text has no need.
            let seconds = timer.remainingSeconds
            statusLine = String(format: "%@ · %d:%02d left", description, seconds / 60, seconds % 60)
        } else {
            statusLine = pauseStatus
        }
        toolTip = "bradipo · \(description)"
        accessibilityLabel = pauseStatus == nil
            ? "bradipo, \(description), \(timer.spokenRemainingTime(locale: locale))" : "bradipo, \(description)"
        let kind = timer.breakKind.title.capitalized
        breakActionTitle = timer.phase == .resting ? "Stop \(kind)" : "Take a \(kind)"
        // A meeting or an app in front keeps a break from starting by hand, also outside working hours, where one can
        // otherwise start. A pause by hand keeps it from starting whatever the activity, and during a break the break
        // action stops it.
        let actionHold = timer.phase == .working && !timer.isManuallyPaused ? activityStatus : nil
        breakActionSubtitle = actionHold ?? Self.breakActionSubtitle(for: timer)
        longBreakActionSubtitle = actionHold ?? "Starts a new cycle"
        snoozeActionTitle = "Snooze \(kind)"
        snoozeActionSubtitle = timer.snoozeLength.map { "Back in \(DurationDraft.title(Int($0)))" }
            ?? "Waits for working hours"
        snoozeChoicesTitle = "Snooze \(kind) For"
    }

    /// What a meeting or an app in front that holds breaks is doing, such as "Discord is using the mic", "Mic in use",
    /// "Camera in use" or "Factorio is in front", which the line at the top says of a break it holds and the break
    /// actions say while it keeps them from starting one. Nil for any other activity.
    private static func activityDescription(_ activity: ActivityState, meetingCause: MeetingCause?) -> String? {
        switch activity {
        case .meeting: meetingDescription(meetingCause)
        case .appInFront(let name): "\(name) is in front"
        case .active, .unavailable: nil
        }
    }

    private static func meetingDescription(_ cause: MeetingCause?) -> String {
        switch cause {
        case .camera: "Camera in use"
        case .microphone(let app?): "\(app.name) is using the mic"
        case .microphone(nil), nil: "Mic in use"
        }
    }

    /// Says when reminders are back at `start`, seen from `date`: "at 9:00" for the same day, "tomorrow at 9:00",
    /// "Monday at 9:00" two to six days ahead, or "7 December at 9:00" a week or more away, with its year when that
    /// isn't the year of `date`.
    private static func outsideWorkingHoursDescription(back start: Date?, from date: Date, in calendar: Calendar,
                                                       locale: Locale) -> String {
        guard let start else { return "Outside working hours" }
        let when = DayAndTime(of: start, from: date, in: calendar, locale: locale)
        return "Outside working hours · Back \(when.day.map { "\($0) " } ?? "")at \(when.time)"
    }

    /// Says when a timed pause ends, seen from `date`: "until 15:30" for the same day, "until tomorrow at 9:00",
    /// "until Monday at 9:00" two to six days ahead, or "until 7 December at 9:00" a week or more away, with its year
    /// when that isn't the year of `date`. An end that isn't on a whole minute, as a link can set, names its second
    /// too, as in "until 15:30:59".
    private static func pauseDescription(until end: Date?, from date: Date, in calendar: Calendar,
                                         locale: Locale) -> String {
        guard let end else { return "Reminders paused" }
        let when = DayAndTime(of: end, from: date, in: calendar, locale: locale)
        return "Reminders paused until \(when.day.map { "\($0) at " } ?? "")\(when.time)"
    }

    /// Snoozing an early long break or changing the cycle length can put a long break next before all the short
    /// breaks have been taken. Describe the next break using the current schedule.
    private static func breakActionSubtitle(for timer: BreakTimer) -> String? {
        guard timer.longBreaksEnabled else { return nil }
        let remaining = timer.shortBreaksRemaining
        return switch (timer.phase, timer.breakKind, remaining) {
        case (.resting, .long, _): "Next cycle · \(shortBreakCountLabel(remaining))"
        // As for the menu's other "Take a Long Break", which offers it while a short break is next.
        case (.working, .long, _): "Starts a new cycle"
        case (_, .short, 0): "Long break next"
        case (_, .short, _): "\(shortBreakCountLabel(remaining)) until the long break"
        }
    }

    private static func shortBreakCountLabel(_ count: Int) -> String {
        "\(count) short \(count == 1 ? "break" : "breaks")"
    }
}
