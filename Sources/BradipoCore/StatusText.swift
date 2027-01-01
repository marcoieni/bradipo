import Foundation

/// The words that go with the countdown in the menu bar, for the state of its timer: the countdown's tooltip and what
/// VoiceOver reads for it, and, in its menu, the break actions, the snooze button and the timer's status.
public struct StatusText: Sendable {
    /// What the timer is counting down to, or what holds it. The menu shows this during a break, snooze or hold.
    public let statusLine: String
    /// The countdown's tooltip, such as "bradipo · Until short break", "bradipo · Short break snoozed" or
    /// "bradipo · Reminders paused until 15:30".
    public let toolTip: String
    /// What VoiceOver reads for the countdown, such as "bradipo, Until short break, 4 minutes, 47 seconds remaining".
    ///
    /// While something holds the countdown, its reason is what matters. The time it holds would read as how long that
    /// lasts, as in "until 15:30, 12 minutes remaining", and outside working hours, during a meeting or while an app
    /// holds a break it's only the full interval or zero.
    public let accessibilityLabel: String
    /// What VoiceOver reads for the countdown at the top of the menu, such as "Short break, 1 minute, 57 seconds
    /// remaining" or "Reminders paused until 15:30": the same as `accessibilityLabel` without the app's name, as the
    /// menu is bradipo's.
    ///
    /// It keeps the timer's status also while the line under the countdown shows it. That line is a section header,
    /// which the keyboard skips as it moves through the menu. During a hold or a snooze the keyboard stops at the
    /// countdown, the one place it can learn why. During a break it hears there which break is running, as the item
    /// that stops the break also says.
    public let menuAccessibilityLabel: String

    // Only the open menu needs the action labels. Format them on demand from the same tick as the status item.
    private let timer: BreakTimer
    private let locale: Locale
    private let activityStatus: String?

    /// "Take a Short Break" or "Take a Long Break", whichever is next, or "Stop Short Break" or "Stop Long Break"
    /// during one.
    public var breakActionTitle: String {
        let short = timer.breakKind == .short
        if timer.phase == .resting {
            return String(bradipo: short ? "Stop Short Break" : "Stop Long Break", locale: locale)
        }
        return String(bradipo: short ? "Take a Short Break" : "Take a Long Break", locale: locale)
    }

    /// Where the break action stands in the cycle of short breaks before a long one, such as "2 before the long break",
    /// "Long break next" during the last of them, or "Next cycle · 3 short breaks" during the long break. In English,
    /// the count of the short breaks to come doesn't name them, as the title right above it, "Take a Short Break" or
    /// "Stop Short Break", already does, and the line is shorter without them. Some languages, such as Arabic and
    /// Persian, keep the noun.
    /// Between breaks, while the long break is next, the title already names it, and taking it is what starts a new
    /// cycle. While long breaks are off, there's no cycle to count. Either way it's nil unless a meeting or an app in
    /// front holds the break action. The item then gains this line as a call starts or an app that holds breaks comes
    /// to the front, and loses it as that ends.
    ///
    /// While a meeting or an app in front keeps a break from starting by hand, it says what does instead, such as
    /// "Discord is using the mic", "Camera in use" or "Factorio is in front". The item is greyed out then, also before
    /// a break is due or outside working hours, when the timer's status doesn't say why. So is the item below it that
    /// takes the long break early. That item has nothing under its title, as the same thing holds both and this line,
    /// right above it, already says what, so the menu says it once. An app that's only open greys out neither.
    ///
    /// During a strict break, it says why the item that stops the break is greyed out, in the setting's own words.
    /// They're short, as an open menu doesn't get wider when the break starts.
    public var breakActionSubtitle: String? {
        if timer.phase == .resting, !timer.canStopBreak { return Setting.strictBreaks.title(in: locale) }
        // A pause by hand keeps a break from starting whatever the activity, and during a break the action stops it.
        if timer.phase == .working, !timer.isManuallyPaused, !timer.canStartBreak, let activityStatus {
            return activityStatus
        }
        return Self.breakActionSubtitle(for: timer, locale: locale)
    }

    /// "Snooze Short Break" or "Snooze Long Break", the name that VoiceOver and Voice Control know the button beside
    /// the countdown by during a break, when it snoozes the break that's running.
    public var snoozeActionTitle: String {
        String(bradipo: timer.breakKind == .short ? "Snooze Short Break" : "Snooze Long Break", locale: locale)
    }

    /// What that button's tooltip says it does: the title of the banner's snooze button, such as "Snooze 2 min", or,
    /// outside working hours, when a snoozed break waits for them, that button's VoiceOver name, "Snooze until working
    /// hours", as its title is just "Snooze" then.
    public var snoozeActionHelp: String {
        timer.snoozeLength.map { Self.snoozeTitle(lasting: $0, locale: locale) }
            ?? String(bradipo: "Snooze until working hours", locale: locale)
    }

    /// - Parameters:
    ///   - meetingCause: What made the last sample a meeting, which the text names while a meeting holds a due break or
    ///     keeps one from starting by hand.
    ///   - nextWorkingHoursBoundary: The next moment at which working hours begin or end, if there is one. Outside
    ///     them, it's when reminders are back. It's only read then.
    ///   - date: The moment the wall clock reads, from which the text says when a pause ends or reminders are back.
    ///   - calendar: Days and times are in its time zone and its calendar.
    ///   - locale: An explicit locale for both text and dates. By default the text uses the app's translation
    ///     and dates use that language with the Mac's regional conventions.
    public init(for timer: BreakTimer, meetingCause: MeetingCause?,
                nextWorkingHoursBoundary: @autoclosure () -> Date?, at date: Date, in calendar: Calendar,
                locale suppliedLocale: Locale? = nil) {
        let locale = suppliedLocale ?? .interface
        self.locale = locale
        self.timer = timer
        let kind = timer.breakKind
        // Text that names the kind of break has a sentence for each kind, rather than the kind's name put into one,
        // so that a language can make the rest of the sentence agree with the name.
        func forKind(_ short: String.LocalizationValue, _ long: String.LocalizationValue) -> String {
            String(bradipo: kind == .short ? short : long, locale: locale)
        }
        // The meeting or the app that holds breaks, if the last sample found one.
        activityStatus = Self.activityDescription(timer.activity, meetingCause: meetingCause, locale: locale)
        func dayAndTime(_ moment: Date) -> DayAndTime {
            DayAndTime(of: moment, from: date, in: calendar, locale: suppliedLocale ?? .interfaceDates)
        }
        // What holds the countdown, if anything does.
        let pauseStatus: String? = switch timer.pauseReason {
        case .manual: Self.pauseDescription(until: timer.pauseEnd.map(dayAndTime), locale: locale)
        case .outsideWorkingHours: Self.outsideWorkingHoursDescription(back: nextWorkingHoursBoundary().map(dayAndTime),
                                                                       locale: locale)
        // The timer's activity is what holds the due break.
        case .meeting, .appInFront, .appOpen:
            activityStatus.map { forKind("Short break due · \($0)", "Long break due · \($0)") }
        case .unavailable: String(bradipo: "Paused · Mac is away", locale: locale)
        case nil: nil
        }
        // Between breaks the countdown names the upcoming break, including whether it was snoozed.
        let nextBreak = timer.isSnoozed ? forKind("Short break snoozed", "Long break snoozed")
            : forKind("Until short break", "Until long break")
        statusLine = pauseStatus ?? (timer.phase == .resting ? kind.title(in: locale) : nextBreak)
        toolTip = "bradipo · \(statusLine)"
        menuAccessibilityLabel = pauseStatus == nil
            ? "\(statusLine), \(timer.spokenRemainingTime(locale: locale))" : statusLine
        accessibilityLabel = "bradipo, \(menuAccessibilityLabel)"
    }

    /// What snoozing a break for `length` is called, such as "Snooze 2 min": the banner's snooze button, and the
    /// tooltip of the menu's.
    public static func snoozeTitle(lasting length: TimeInterval, locale: Locale = .interface) -> String {
        String(bradipo: "Snooze \(DurationDraft.title(Int(length), in: locale))", locale: locale)
    }

    /// Why a strict break can't be stopped, or snoozed: on the banner, in place of its Snooze and Stop buttons.
    public static func strictBreakNote(in locale: Locale = .interface) -> String {
        String(bradipo: "Strict breaks can't be stopped", locale: locale)
    }

    /// What a meeting or an app that holds breaks is doing, such as "Discord is using the mic", "Mic in use",
    /// "Camera in use", "Factorio is in front" or "Factorio is open", which the timer's status says of a break it holds
    /// and the break action says while it keeps the break actions from starting one. Nil for any other activity.
    private static func activityDescription(_ activity: ActivityState, meetingCause: MeetingCause?,
                                            locale: Locale) -> String? {
        switch activity {
        case .meeting: meetingDescription(meetingCause, locale: locale)
        case .appInFront(let name): String(bradipo: "\(name) is in front", locale: locale)
        case .fullScreen(let name): String(bradipo: "\(name) is in full screen", locale: locale)
        case .appOpen(let name): String(bradipo: "\(name) is open", locale: locale)
        case .active, .unavailable: nil
        }
    }

    private static func meetingDescription(_ cause: MeetingCause?, locale: Locale) -> String {
        switch cause {
        case .camera: String(bradipo: "Camera in use", locale: locale)
        case .microphone(let app?): String(bradipo: "\(app.name) is using the mic", locale: locale)
        case .microphone(nil), nil: String(bradipo: "Mic in use", locale: locale)
        }
    }

    /// Says when reminders are back: "at 9:00" for the same day, "tomorrow at 9:00",
    /// "Monday at 9:00" two to six days ahead, or "7 December at 9:00" a week or more away, with its year when that
    /// isn't the current year.
    private static func outsideWorkingHoursDescription(back when: DayAndTime?, locale: Locale) -> String {
        guard let when else { return String(bradipo: "Outside working hours", locale: locale) }
        let time = when.time
        return switch when.day {
        case .today: String(bradipo: "Outside working hours · Back at \(time)", locale: locale)
        case .tomorrow: String(bradipo: "Outside working hours · Back tomorrow at \(time)", locale: locale)
        case .weekday(let day): String(bradipo: "Outside working hours · Back \(day) at \(time)", locale: locale)
        case .date(let day):
            String(bradipo: "Outside working hours · Back %@ at %@ (date)",
                   english: "Outside working hours · Back \(day) at \(time)", locale: locale)
        }
    }

    /// Says when a timed pause ends: "until 15:30" for the same day, "until tomorrow at 9:00",
    /// "until Monday at 9:00" two to six days ahead, or "until 7 December at 9:00" a week or more away, with its year
    /// when that isn't the current year. An end that isn't on a whole minute, as a link can set, names its second
    /// too, as in "until 15:30:59".
    private static func pauseDescription(until when: DayAndTime?, locale: Locale) -> String {
        guard let when else { return String(bradipo: "Reminders paused", locale: locale) }
        let time = when.time
        return switch when.day {
        case .today: String(bradipo: "Reminders paused until \(time)", locale: locale)
        case .tomorrow: String(bradipo: "Reminders paused until tomorrow at \(time)", locale: locale)
        case .weekday(let day): String(bradipo: "Reminders paused until \(day) at \(time)", locale: locale)
        case .date(let day):
            String(bradipo: "Reminders paused until %@ at %@ (date)",
                   english: "Reminders paused until \(day) at \(time)", locale: locale)
        }
    }

    /// Snoozing an early long break or changing the cycle length can put a long break next before all the short
    /// breaks have been taken. Describe the next break using the current schedule.
    private static func breakActionSubtitle(for timer: BreakTimer, locale: Locale) -> String? {
        guard timer.longBreaksEnabled else { return nil }
        let remaining = timer.shortBreaksRemaining
        return switch (timer.phase, timer.breakKind, remaining) {
        case (.resting, .long, _): String(bradipo: "Next cycle · \(number: remaining) short breaks", locale: locale)
        // The title says the long break is next, and taking it is what starts a new cycle.
        case (.working, .long, _): nil
        case (_, .short, 0): String(bradipo: "Long break next", locale: locale)
        // The title names the short breaks that it counts.
        case (_, .short, _): String(bradipo: "\(number: remaining) before the long break", locale: locale)
        }
    }
}
