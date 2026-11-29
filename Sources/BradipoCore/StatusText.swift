import Foundation

/// The words that go with the countdown in the menu bar, for the state of its timer: the countdown's tooltip and what
/// VoiceOver reads for it, and, in its menu, the break action, the snooze action and the line that says what holds
/// the countdown.
public struct StatusText: Sendable {
    /// What holds the countdown, such as "Reminders paused until 15:30" or "Short break due · Camera in use", for the
    /// line at the top of the menu. Nil while nothing holds it.
    public let pauseStatus: String?
    /// The countdown's tooltip, such as "bradipo · Work interval", "bradipo · Short break snoozed" or
    /// "bradipo · Reminders paused until 15:30".
    public let toolTip: String
    /// What VoiceOver reads for the countdown, such as "bradipo, Work interval, 4 minutes, 47 seconds remaining".
    ///
    /// While something holds the countdown, its reason is what matters. The time it holds would read as how long that
    /// lasts, as in "until 15:30, 12 minutes remaining", and outside working hours or during a meeting it's only the
    /// full interval or zero.
    public let accessibilityLabel: String
    /// "Take a Short Break" or "Take a Long Break", whichever is next, or "Stop Short Break" or "Stop Long Break"
    /// during one.
    public let breakActionTitle: String
    /// Where the break action stands in the cycle of short breaks before a long one, such as "2 short breaks until the
    /// long break". Nil while long breaks are off.
    public let breakActionSubtitle: String?
    /// "Snooze Short Break" or "Snooze Long Break", for the item that snoozes the break that's running. The menu shows
    /// it only during a break while snoozes are on.
    public let snoozeActionTitle: String
    /// When a break of the kind that's snoozed comes, such as "Back in 2 min". Outside working hours it waits for
    /// them, which the subtitle says instead.
    public let snoozeActionSubtitle: String

    /// - Parameters:
    ///   - meetingCause: What made the last sample a meeting, which the text names while a meeting holds a due break.
    ///   - nextWorkingHoursBoundary: The next moment at which working hours begin or end, if there is one. Outside
    ///     them, it's when reminders are back.
    ///   - date: The moment the wall clock reads, from which the text says when a pause ends or reminders are back.
    ///   - calendar: Days and times are in its time zone and its calendar.
    ///   - locale: The language and conventions of the weekday, the date and the time, and of the time left that
    ///     VoiceOver reads.
    public init(for timer: BreakTimer, meetingCause: MeetingCause?, nextWorkingHoursBoundary: Date?, at date: Date,
                in calendar: Calendar, locale: Locale = .interface) {
        pauseStatus = switch timer.pauseReason {
        case .manual: Self.pauseDescription(until: timer.pauseEnd, from: date, in: calendar, locale: locale)
        case .outsideWorkingHours: Self.outsideWorkingHoursDescription(back: nextWorkingHoursBoundary, from: date,
                                                                       in: calendar, locale: locale)
        case .meeting: "\(timer.breakKind.title) due · \(Self.meetingDescription(meetingCause))"
        case .unavailable: "Paused · Mac is away"
        case nil: nil
        }
        // What holds the countdown, or else the break that's running, or the work interval, which can be counting
        // down to a snoozed break.
        let interval = timer.isSnoozed ? "\(timer.breakKind.title) snoozed" : "Work interval"
        let description = pauseStatus ?? (timer.phase == .resting ? timer.breakKind.title : interval)
        toolTip = "bradipo · \(description)"
        accessibilityLabel = pauseStatus == nil
            ? "bradipo, \(description), \(timer.spokenRemainingTime(locale: locale))" : "bradipo, \(description)"
        let kind = timer.breakKind.title.capitalized
        breakActionTitle = timer.phase == .resting ? "Stop \(kind)" : "Take a \(kind)"
        breakActionSubtitle = Self.breakActionSubtitle(for: timer)
        snoozeActionTitle = "Snooze \(kind)"
        snoozeActionSubtitle = timer.snoozeLength.map { "Back in \(DurationDraft.title(Int($0)))" }
            ?? "Waits for working hours"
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

    private static func breakActionSubtitle(for timer: BreakTimer) -> String? {
        guard timer.longBreaksEnabled else { return nil }
        let remaining = timer.shortBreaksRemaining
        if timer.phase == .resting && timer.breakKind == .long {
            return "Next cycle · \(shortBreakCountLabel(remaining))"
        }
        if remaining == 0 {
            let total = timer.shortBreaksBeforeLongBreak
            return total == 1 ? "Short break taken" : "All \(shortBreakCountLabel(total)) taken"
        }
        return "\(shortBreakCountLabel(remaining)) until the long break"
    }

    private static func shortBreakCountLabel(_ count: Int) -> String {
        "\(count) short \(count == 1 ? "break" : "breaks")"
    }
}
