import Foundation

/// How a break started, as the break history keeps it. Its raw value is what the history saves, so it can't change.
public enum BreakStart: String, Sendable {
    /// The work interval ran out, possibly after a meeting or an app in front held the break for a while, and the
    /// grace period after that.
    case due
    /// Someone started it, such as from the menu or with a link, also as it was coming due.
    case byHand = "hand"
    /// It came back once a snooze had gone by.
    case afterSnooze = "snooze"
}

/// How a break ended, as the break history keeps it. Like the history, it says what the reminder did, not whether
/// anyone rested. Its raw value is what the history saves, so it can't change.
public enum BreakEnd: String, Sendable {
    case ranFullLength = "full"
    /// Someone stopped it.
    case stopped = "stop"
    /// Someone snoozed it, also by pausing reminders during it, and also outside working hours, where no snooze
    /// follows.
    case snoozed = "snooze"
    /// Time away ended it, such as the screen locking, also once the break's length had gone by without a tick to
    /// end it first.
    case timeAway = "away"
}

/// Time away from the Mac, on the clock that `BreakTimer.tick` measures it on.
struct TimeAway: Equatable, Sendable {
    let start: TimeInterval
    let end: TimeInterval
    var length: TimeInterval { end - start }
}

/// What bradipo's reminder did with each break: when a break started and ended, its kind, and how it started and
/// ended, and time away that counted as the long break. It says what the reminder did, as bradipo can't tell whether
/// anyone rested, and it keeps no scores, streaks or goals.
///
/// Its dates are on the wall clock, which can be set back or forward, so entries can be out of order, end before they
/// start, or lie in the future. Nothing here relies on their order.
public struct BreakHistory: Equatable, Sendable {
    /// A break that ran, or time away that counted as the long break.
    public struct Entry: Equatable, Sendable {
        public enum Outcome: Equatable, Sendable {
            case `break`(BreakKind, started: BreakStart, ended: BreakEnd)
            /// Time away counted as the long break and started a new cycle, as `BreakTimer.tick` explains. No break
            /// ran: the entry spans the time away, from when the person left until they came back.
            case timeAwayCountedAsLongBreak
        }

        /// When the break started, or the time away began.
        public let start: Date
        /// When the break ended, or the time away did. The clock can be set during a break, so it can come before
        /// `start`.
        public let end: Date
        public let outcome: Outcome

        public init(start: Date, end: Date, outcome: Outcome) {
            self.start = start
            self.end = end
            self.outcome = outcome
        }
    }

    /// What the history holds for one day: how many breaks ended each way, and how many times time away counted as
    /// the long break.
    public struct Day: Equatable, Sendable {
        /// The day's first moment, which is after midnight on a day that begins late, such as at 1:00 when the clocks
        /// skip midnight.
        public let start: Date
        public private(set) var ranFullLength = 0
        public private(set) var stopped = 0
        public private(set) var snoozed = 0
        public private(set) var endedByTimeAway = 0
        /// No break ran then, as the person was away.
        public private(set) var timeAwayCountedAsLongBreak = 0

        /// The day that `interval` spans, with the entries that started during it.
        init(_ interval: DateInterval, entries: [Entry]) {
            start = interval.start
            // Not `interval.contains`, which also takes in its end, the next day's first moment. Not
            // `entry.start >= interval.start`: `Date`'s `>=` is new in macOS 27.2, and CI tests on an older macOS.
            for entry in entries where !(entry.start < interval.start) && entry.start < interval.end {
                switch entry.outcome {
                case .break(_, _, .ranFullLength): ranFullLength += 1
                case .break(_, _, .stopped): stopped += 1
                case .break(_, _, .snoozed): snoozed += 1
                case .break(_, _, .timeAway): endedByTimeAway += 1
                case .timeAwayCountedAsLongBreak: timeAwayCountedAsLongBreak += 1
                }
            }
        }
    }

    /// Turns each change to the timer into the entry that it adds to the history, if any. Like `BreakEvent`, it
    /// compares the timer before and after each call that changes it, so every way to start or end a break is
    /// covered, from the menu, the banner, a link, a pause, a tick or time away.
    ///
    /// It records a break as the break ends, so it remembers when the running one started, in memory. A break that's
    /// running as bradipo quits, or as an update relaunches it, doesn't end, just as its end script doesn't run then,
    /// so it isn't recorded. Nor is one that was already running when the recorder was made. Restarting the timer
    /// during a break starts the same break over, which changes nothing here: its entry runs from its first start.
    ///
    /// In the same way, it records time away that counts as the long break, which the timer counts only as it ends,
    /// only if it saw the time away begin. Time away that began before the recorder was made, such as while the
    /// history was off or before it was cleared, isn't recorded, even once the timer counts it.
    public struct Recorder: Sendable {
        private var startOfRunningBreak: Date?
        /// Whether the timer is away, and the recorder saw the time away begin.
        private var sawTimeAwayBegin = false

        public init() {}

        /// What one change to a timer adds to the history, from the timer before it and after it, and `date`, the
        /// moment on the wall clock that the change came at. A break is the one that ended. Time away that counted
        /// as the long break began its own length before `date`, measured on the clock the timer measures it on,
        /// which counts the time the Mac sleeps.
        public mutating func entry(from old: BreakTimer, to new: BreakTimer, at date: Date) -> Entry? {
            // Whether the recorder saw the time away that's on, or that this change ends, begin. It's noted before
            // the phases below, as the change that begins time away can also end a break, and forgotten once the time
            // away is over, whether or not the timer counts it as the long break.
            let sawItBegin = sawTimeAwayBegin || (!old.isAway && new.isAway)
            sawTimeAwayBegin = sawItBegin && new.isAway
            switch (old.phase, new.phase) {
            case (.working, .resting):
                startOfRunningBreak = date
            case (.resting, .working):
                let start = startOfRunningBreak
                startOfRunningBreak = nil
                guard let start, let started = old.runningBreakStart, let ended = new.lastBreakEnd else { return nil }
                // Once a break ends, the timer's `breakKind` is the next break's.
                return Entry(start: start, end: date, outcome: .break(old.breakKind, started: started, ended: ended))
            case (.working, .working), (.resting, .resting):
                break
            }
            // Time away ends a running break as it begins, and no break starts until it's over, so a change that
            // counts it as the long break doesn't end a break. It can start one, as a break started by hand on
            // return does, whose start is noted above.
            guard sawItBegin, let away = new.lastTimeAwayCountedAsLongBreak,
                  away != old.lastTimeAwayCountedAsLongBreak else {
                return nil
            }
            return Entry(start: date.addingTimeInterval(-away.length), end: date,
                         outcome: .timeAwayCountedAsLongBreak)
        }
    }

    /// How many days the history keeps, today and the days before it, which are the days that Settings lists.
    /// Nothing older is shown, so nothing older is kept.
    public static let dayCount = 7

    /// How many entries the history keeps at most, whatever their dates. Lengths can be as short as a second, so a
    /// second of work and a second of break, with long breaks off, add over 40,000 breaks a day, and each break that
    /// ends saves the whole history again, so its size has a bound of its own. The default schedule, a break after
    /// each 20 minutes of work, stays well under it: without snoozes, each of which adds an entry, or breaks started
    /// by hand, it adds at most 72 a day even around the clock, or about 90 with time away that counts as each long
    /// break, so about 630 in `dayCount` days. Saved, this many entries take about 450 KB, and half a megabyte at most.
    public static let maximumEntryCount = 10_000

    /// In the order they were added, which needn't be the order of their dates.
    public private(set) var entries: [Entry]

    public init(entries: [Entry] = []) {
        self.entries = entries
    }

    /// Adds `entry`, and leaves out the entries that the history doesn't keep at `date`, the moment of the change, in
    /// the days of `calendar`, as `leaveOutOldEntries` explains. That leaves out `entry` too if it started before the
    /// oldest day listed, such as time away that began before that day.
    public mutating func add(_ entry: Entry, at date: Date, in calendar: Calendar) {
        entries.append(entry)
        leaveOutOldEntries(at: date, in: calendar)
    }

    /// Leaves out the entries that started before the oldest of the `dayCount` days that `recentDays` lists at `date`,
    /// in the days of `calendar`, and returns whether there were any. Those that start after `date`, as after the
    /// clock was set back, stay. At a moment while the clock is set far ahead, it leaves out what it would leave out at
    /// that time. Past `maximumEntryCount`, the entries added earliest are left out too, whatever their dates, so that
    /// a history with more, such as one that another version saved, comes back to it.
    @discardableResult
    public mutating func leaveOutOldEntries(at date: Date, in calendar: Calendar) -> Bool {
        let count = entries.count
        // A calendar that can't tell where a day begins, which a real one can, leaves out none by their dates.
        let cutoff = Self.days(Self.dayCount, at: date, in: calendar).last?.start ?? .distantPast
        entries.removeAll { $0.start < cutoff }
        entries.removeFirst(max(0, entries.count - Self.maximumEntryCount))
        return entries.count < count
    }

    /// The day of `date` and the days before it, `count` in all and newest first, so the first is today's when
    /// `date` is now. There can be fewer if `calendar` can't tell where a day begins, which a real calendar can.
    ///
    /// The days are those of `calendar` and its time zone as the history is read. Entries keep moments rather than
    /// days, so after a change of time zone they count on the days they fall on there. Each day runs from its first
    /// moment until the next day's, also when daylight saving time makes it 23 or 25 hours long, or it begins late.
    ///
    /// An entry counts on the day it started, so a break from 23:59 to 0:01 counts on the day before. So does a
    /// night away that counted as the long break, which the timer only counts once the person is back in the morning.
    public func recentDays(_ count: Int, at date: Date, in calendar: Calendar) -> [Day] {
        Self.days(count, at: date, in: calendar).map { Day($0, entries: entries) }
    }

    /// What each of the days that `recentDays` lists spans, newest first.
    private static func days(_ count: Int, at date: Date, in calendar: Calendar) -> [DateInterval] {
        var days: [DateInterval] = []
        var interval = calendar.dateInterval(of: .day, for: date)
        while let day = interval, days.count < count {
            days.append(day)
            // The moment before a day begins is in the day before it. Going back 24 hours from the day's start
            // instead would skip a day of 23 hours, as the clocks go forward.
            interval = calendar.dateInterval(of: .day, for: day.start.addingTimeInterval(-1))
        }
        return days
    }
}

extension BreakHistory {
    private static let savedVersion = 1

    /// The history as `savedData` holds it.
    private struct Saved: Codable {
        var version: Int
        var entries: [SavedEntry]
    }

    /// An entry as saved: an array of its start and end, in seconds since 1970 rounded down to the second, then
    /// `"away"` for time away that counted as the long break, or else the break's kind, `"short"` or `"long"`, and
    /// the raw values of how it started and ended, as in `[1796461200, 1796461320, "short", "due", "full"]`. Rounded
    /// down, a moment stays on its day, as each day begins on a whole second.
    private struct SavedEntry: Codable {
        /// Nil for an entry that this version can't read.
        var entry: Entry?

        init(_ entry: Entry) {
            self.entry = entry
        }

        /// Never fails, so that an entry this version can't read, such as one of a kind that a later version adds,
        /// leaves out only itself.
        init(from decoder: any Decoder) {
            entry = try? Self.entry(from: decoder)
        }

        private static func entry(from decoder: any Decoder) throws -> Entry? {
            var values = try decoder.unkeyedContainer()
            let start = try Date(timeIntervalSince1970: values.decode(Double.self))
            let end = try Date(timeIntervalSince1970: values.decode(Double.self))
            let kind: BreakKind
            switch try values.decode(String.self) {
            case "away": return Entry(start: start, end: end, outcome: .timeAwayCountedAsLongBreak)
            case "short": kind = .short
            case "long": kind = .long
            default: return nil
            }
            guard let started = try BreakStart(rawValue: values.decode(String.self)),
                  let ended = try BreakEnd(rawValue: values.decode(String.self)) else { return nil }
            return Entry(start: start, end: end, outcome: .break(kind, started: started, ended: ended))
        }

        func encode(to encoder: any Encoder) throws {
            var values = encoder.unkeyedContainer()
            guard let entry else { return }
            // Converting to seconds since 1970 first can round the last moment before midnight into the next day.
            func wholeSecondsSince1970(_ date: Date) -> TimeInterval {
                date.timeIntervalSinceReferenceDate.rounded(.down) + Date.timeIntervalBetween1970AndReferenceDate
            }
            try values.encode(wholeSecondsSince1970(entry.start))
            try values.encode(wholeSecondsSince1970(entry.end))
            switch entry.outcome {
            case .break(let kind, let started, let ended):
                try values.encode(kind == .short ? "short" : "long")
                try values.encode(started.rawValue)
                try values.encode(ended.rawValue)
            case .timeAwayCountedAsLongBreak:
                try values.encode("away")
            }
        }
    }

    /// The history saved as `data`, which `savedData` makes. Data that's missing, damaged, or saved by a later
    /// version in a form this one can't read is an empty history, and an entry that this version can't read is left
    /// out, so neither keeps bradipo from starting or from recording. Its moments are to the second.
    public init(savedData data: Data?) {
        guard let data, let saved = try? JSONDecoder().decode(Saved.self, from: data),
              saved.version == Self.savedVersion else {
            self.init()
            return
        }
        self.init(entries: saved.entries.compactMap(\.entry))
    }

    /// The history in a compact form to save, which `init(savedData:)` reads. Its moments are rounded down to the
    /// second.
    public var savedData: Data {
        // A date from the clock is always a number that JSON can hold, so this doesn't fail.
        (try? JSONEncoder().encode(Saved(version: Self.savedVersion, entries: entries.map(SavedEntry.init)))) ?? Data()
    }
}
