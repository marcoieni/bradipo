import Foundation

/// An action that another app asks for with a `bradipo://` link, such as a hotkey in Raycast or a shortcut.
///
/// Each one is an action of the status menu, or two of them: a pause during a break snoozes the break first. None
/// changes a setting, quits bradipo or answers with anything, so a link that a web page opens can do no more than the
/// menu can. Like a click, it can start or end a break, which runs the script and the shortcut that Settings chooses
/// for that, but no link chooses them.
public enum RemoteCommand: Equatable, Sendable {
    /// Pauses reminders until `end`, or until they're resumed if it's nil. During a break, it snoozes the break first:
    /// the menu's snooze button takes the pause button's place then, and pausing takes a click on each.
    case pause(until: Date?)
    case resume
    /// Resumes reminders that are paused by hand, or else pauses them as `pause` does.
    case togglePause(until: Date?)
    case takeBreak
    case takeLongBreak
    case stopBreak
    case snoozeBreak
    case restartTimer
    /// Adds `minutes`, from 1 to `maximumMoveMinutes`, to the countdown, as the + button adds one.
    case addTime(minutes: Int)
    /// Takes `minutes`, from 1 to `maximumMoveMinutes`, from the countdown, as the − button takes one.
    case removeTime(minutes: Int)
    case openSettings

    /// The longest pause a link can ask for in minutes, which is a week.
    public static let maximumPauseMinutes = 7 * 24 * 60
    /// The most minutes a link can add to the countdown or take from it, 99, as the countdown goes no further than
    /// 99:59.
    public static let maximumMoveMinutes = ScheduleLimits.longestSeconds / 60

    /// Why a link is turned away. A link that's read loosely could do something other than what was meant, such as
    /// pause indefinitely for a mistyped `?minute=30`.
    public enum ParseError: Error, Equatable, Sendable {
        case notABradipoLink
        /// The link has something besides a command and its parameters, such as a path, a port or a fragment.
        case unexpectedPart
        case unknownCommand
        /// A parameter the command doesn't take, which includes any parameter of a command that takes none.
        case unexpectedParameter
        case repeatedParameter
        case missingValue
        /// Both `minutes` and `until`, which leave it unclear when the pause ends.
        case conflictingParameters
        /// `minutes` isn't a whole number from 1 to the most the command takes: a week's worth for a pause, or
        /// `maximumMoveMinutes` for the countdown.
        case invalidMinutes
        /// `until` isn't a moment in one of the formats the link can use.
        case invalidMoment
        /// `until` names a moment that isn't still to come.
        case momentHasPassed
    }

    /// What a command does in the menu at a given moment. A toggle is either of the two actions it toggles between.
    public enum Action: Equatable, Sendable {
        /// Pauses reminders as `BreakTimer.pause(until:at:)` does, which snoozes a break that's running first.
        case pause(until: Date?)
        case resume
        case takeBreak
        case takeLongBreak
        case stopBreak
        case snoozeBreak
        case restartTimer
        /// Adds `seconds` to the countdown, or takes them from it if they're negative.
        case moveCountdown(by: TimeInterval)
        case openSettings
    }

    /// Reads a link such as `bradipo://pause?minutes=30`, at `now` on the wall clock. The scheme and the command can
    /// be in any case, and the link can end in a slash.
    ///
    /// `pause` and `toggle-pause` can say when the pause ends, either with `minutes`, a length rounded up to the whole
    /// minute as in the menu, or with `until`, which takes one of:
    /// - a date and time with its offset from UTC, as in `2026-12-01T09:00:00+01:00` or `2026-12-01T08:00Z`;
    /// - a date and time on the clock of `calendar`'s time zone, as in `2026-12-01T09:00`;
    /// - a time alone, as in `9:00` or `17:30`, for the next time the clock shows it, which is later today or tomorrow.
    ///
    /// The seconds are optional in each, and a date and time can have a fraction of a second, as in the
    /// `2026-12-01T08:00:00.000Z` of JavaScript's `toISOString()`. A time the clocks skip, as they go forward, ends the
    /// pause when they jump past it, and a time they show twice, as they go back, ends it the first time.
    ///
    /// `add-time` and `remove-time` move the countdown by a minute, as the + and − buttons do, or by `minutes`, a whole
    /// number up to `maximumMoveMinutes`.
    public init(_ url: URL, now: Date, calendar: Calendar) throws(ParseError) {
        guard url.scheme?.lowercased() == "bradipo" else { throw .notABradipoLink }
        // A command, then only an optional slash and the parameters: no user, password, port, path or fragment.
        // This checks the link as Foundation hands it over. `URLComponents` can't stand in: it reports a part it
        // can't decode, such as the `%FF` in `bradipo://%FF@pause`, as missing, and a port too big for a number, or
        // with no digits, as none at all. A percent-encoded command, such as `p%61use`, isn't one.
        guard let shape = url.absoluteString.wholeMatch(of: #/(?i)bradipo://(?<command>[^/?#:@]*)/?(?:\?[^#]*)?/#),
              let link = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw .unexpectedPart }
        let parameters = try Self.parameters(link.queryItems ?? [])
        let name = shape.command.lowercased()
        switch name {
        case "pause": self = .pause(until: try Self.pauseEnd(parameters, now: now, calendar: calendar))
        case "toggle-pause": self = .togglePause(until: try Self.pauseEnd(parameters, now: now, calendar: calendar))
        case "add-time": self = .addTime(minutes: try Self.countdownMove(parameters))
        case "remove-time": self = .removeTime(minutes: try Self.countdownMove(parameters))
        default:
            guard let command = Self.commandsWithoutParameters[name] else { throw .unknownCommand }
            guard parameters.isEmpty else { throw .unexpectedParameter }
            self = command
        }
    }

    private static let commandsWithoutParameters: [String: RemoteCommand] = [
        "resume": .resume, "take-break": .takeBreak, "take-long-break": .takeLongBreak, "stop-break": .stopBreak,
        "snooze-break": .snoozeBreak, "restart-timer": .restartTimer, "settings": .openSettings,
    ]

    /// What the menu would do for the command while the timer is in `timer`'s state, or nil if the menu doesn't
    /// offer it then, as it greys out or hides the item. A pause during a break, which has no pause button then, is
    /// what the menu takes for it: the snooze, then the pause.
    ///
    /// It goes by what the timer knows for certain. Whether a meeting, an app in front or time away holds a break
    /// needs a fresh look at the Mac, which starting the break takes.
    public func action(for timer: BreakTimer) -> Action? {
        let working = timer.phase == .working
        switch self {
        // While reminders are paused, this changes when the pause ends, as choosing again in the menu does. During a
        // break, the timer snoozes it before it pauses, which it can't do with a strict one.
        case .pause(let end): return working || timer.canSnooze ? .pause(until: end) : nil
        case .resume: return timer.isManuallyPaused ? .resume : nil
        case .togglePause(let end):
            return (timer.isManuallyPaused ? Self.resume : .pause(until: end)).action(for: timer)
        // During a break the menu's break action stops it instead, which a link asks for with `stop-break`.
        case .takeBreak: return working && !timer.isManuallyPaused ? .takeBreak : nil
        case .takeLongBreak: return working && !timer.isManuallyPaused && timer.longBreaksEnabled ? .takeLongBreak : nil
        // The menu offers neither between breaks, and greys them out during a strict break.
        case .stopBreak: return timer.canStopBreak ? .stopBreak : nil
        case .snoozeBreak: return timer.canSnooze ? .snoozeBreak : nil
        case .restartTimer: return .restartTimer
        // The menu and the banner grey out a button that can't move the countdown, such as − with 1:00 or less to go.
        // A link moves it by all the minutes it asks for or not at all, rather than by fewer than it says.
        case .addTime(let minutes), .removeTime(let minutes):
            // A command made in code can hold a number of minutes that no link can ask for.
            guard (1...Self.maximumMoveMinutes).contains(minutes) else { return nil }
            let length = TimeInterval(minutes) * BreakTimer.countdownStep
            let seconds = if case .removeTime = self { -length } else { length }
            return timer.canMoveCountdown(by: seconds) ? .moveCountdown(by: seconds) : nil
        case .openSettings: return .openSettings
        }
    }

    /// The values by name. `URLComponents` takes a `+` for itself, not for a space, so an offset such as `+01:00`
    /// needs no percent-encoding.
    private static func parameters(_ items: [URLQueryItem]) throws(ParseError) -> [String: String] {
        var values: [String: String] = [:]
        for item in items {
            guard values[item.name] == nil else { throw .repeatedParameter }
            guard let value = item.value, !value.isEmpty else { throw .missingValue }
            values[item.name] = value
        }
        return values
    }

    /// Nil for a pause that lasts until it's resumed.
    private static func pauseEnd(_ parameters: [String: String], now: Date, calendar: Calendar) throws(ParseError)
        -> Date? {
        guard Set(parameters.keys).isSubset(of: ["minutes", "until"]) else { throw .unexpectedParameter }
        switch (parameters["minutes"], parameters["until"]) {
        case (nil, nil):
            return nil
        case (let text?, nil):
            return BreakTimer.endOfPause(lasting: try minutes(text, upTo: maximumPauseMinutes), from: now, in: calendar)
        case (nil, let text?):
            guard let end = moment(text, now: now, calendar: calendar) else { throw .invalidMoment }
            guard now < end else { throw .momentHasPassed }
            return end
        case (_?, _?):
            throw .conflictingParameters
        }
    }

    /// How many minutes `add-time` or `remove-time` moves the countdown: one, as the + and − buttons do, unless the
    /// link says.
    private static func countdownMove(_ parameters: [String: String]) throws(ParseError) -> Int {
        guard Set(parameters.keys).isSubset(of: ["minutes"]) else { throw .unexpectedParameter }
        guard let text = parameters["minutes"] else { return 1 }
        return try minutes(text, upTo: maximumMoveMinutes)
    }

    /// A whole number of minutes from 1 to `maximum`.
    private static func minutes(_ text: String, upTo maximum: Int) throws(ParseError) -> Int {
        // Digits only, as `Int` alone would also take a sign, such as the one in "+5".
        guard text.wholeMatch(of: /[0-9]+/) != nil, let minutes = Int(text), (1...maximum).contains(minutes) else {
            throw .invalidMinutes
        }
        return minutes
    }

    private static func moment(_ text: String, now: Date, calendar: Calendar) -> Date? {
        // ISO 8601 dates are Gregorian whatever calendar the Mac uses, such as the Buddhist one, in which
        // 2026 is 2569.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        if let time = text.wholeMatch(of: /([0-9]{1,2}):([0-9]{2})(?::([0-9]{2}))?/) {
            guard let seconds = secondsAfterMidnight(hour: time.1, minute: time.2, second: time.3),
                  let today = gregorian.firstMoment(showing: seconds, onDayOf: now) else { return nil }
            if now < today { return today }
            // Each day begins as the one before it ends. A day isn't always 24 hours long, as the clocks change.
            return gregorian.dateInterval(of: .day, for: now)
                .flatMap { gregorian.firstMoment(showing: seconds, onDayOf: $0.end) }
        }
        guard let match = text.wholeMatch(of: #/
                (?<year>[0-9]{4}) - (?<month>[0-9]{2}) - (?<day>[0-9]{2})
                T (?<hour>[0-9]{2}) : (?<minute>[0-9]{2}) (?: : (?<second>[0-9]{2}) (?<fraction>\.[0-9]+)? )?
                (?<offset> Z | (?<sign>[+-]) (?<offsetHours>[0-9]{2}) : (?<offsetMinutes>[0-9]{2}) )?
              /#)?.output,
              let year = Int(match.year), let month = Int(match.month), let day = Int(match.day),
              let seconds = secondsAfterMidnight(hour: match.hour, minute: match.minute, second: match.second)
        else { return nil }
        if match.offset != nil {
            // An offset fixes the moment, however the clocks of the Mac's time zone go. `Z` is no offset.
            let hours = match.offsetHours.flatMap { Int($0) } ?? 0
            let minutes = match.offsetMinutes.flatMap { Int($0) } ?? 0
            guard minutes < 60,
                  let zone = TimeZone(secondsFromGMT: (match.sign == "-" ? -1 : 1) * (hours * 3600 + minutes * 60))
            else { return nil }
            gregorian.timeZone = zone
        }
        // Without the check, a day that doesn't exist, such as 30 February, would be taken for a day in the next month.
        guard let date = gregorian.date(from: DateComponents(year: year, month: month, day: day)),
              gregorian.component(.year, from: date) == year, gregorian.component(.month, from: date) == month,
              gregorian.component(.day, from: date) == day else { return nil }
        let fraction = match.fraction.flatMap { Double("0" + $0) } ?? 0
        return gregorian.firstMoment(showing: seconds, fraction: fraction, onDayOf: date)
    }

    private static func secondsAfterMidnight(hour: Substring, minute: Substring, second: Substring?) -> Int? {
        guard let hour = Int(hour), let minute = Int(minute), let second = Int(second ?? "0"),
              hour < 24, minute < 60, second < 60 else { return nil }
        return hour * 3600 + minute * 60 + second
    }
}
