import Foundation

/// Days of the week, by the weekday numbers of `Calendar`: 1 for Sunday through 7 for Saturday.
public struct DaysOfWeek: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The day with this `Calendar` weekday number.
    public init(weekday: Int) {
        rawValue = 1 << (weekday - 1)
    }

    public static let sunday = Self(weekday: 1)
    public static let monday = Self(weekday: 2)
    public static let tuesday = Self(weekday: 3)
    public static let wednesday = Self(weekday: 4)
    public static let thursday = Self(weekday: 5)
    public static let friday = Self(weekday: 6)
    public static let saturday = Self(weekday: 7)
    public static let mondayToFriday: Self = [.monday, .tuesday, .wednesday, .thursday, .friday]
}

/// The hours of each day of the week during which breaks come due, in blocks from one time of day to another.
/// A day without blocks is a day off, but for the hours of the day before that run past midnight into it.
///
/// A block that ends at or before it starts runs past midnight, and the day it starts on decides whether it applies:
/// 22:00 to 6:00 on Fridays covers Friday night, not Thursday night. Equal times cover 24 hours. Blocks that overlap
/// or touch, on the same day or across midnight, act as one.
///
/// The times are on the wall clock, so a block is an hour shorter or longer when the clocks change during it.
/// A time the clocks skip takes effect when they jump past it, even when they jump into the next day, and a time
/// they repeat takes effect the first time. When the clocks skip both times at once, the block doesn't happen that day.
public struct WorkingHours: Equatable, Sendable {
    public struct Block: Equatable, Sendable {
        /// Minutes after midnight.
        public var start: Int
        /// Minutes after midnight.
        public var end: Int

        public init(start: Int, end: Int) {
            precondition((0..<24 * 60).contains(start) && (0..<24 * 60).contains(end))
            self.start = start
            self.end = end
        }

        fileprivate var runsOvernight: Bool { end <= start }

        /// The block as it happens when it starts on the day of `day`, unless the clocks skip it.
        fileprivate func interval(startingOn day: Date, in calendar: Calendar) -> Range<Date>? {
            guard let endDay = runsOvernight ? calendar.date(byAdding: .day, value: 1, to: day) : day,
                  let from = calendar.firstMoment(showing: start * 60, onDayOf: day),
                  let to = calendar.firstMoment(showing: end * 60, onDayOf: endDay), from < to else { return nil }
            return from..<to
        }
    }

    /// Monday to Friday, from 9:00 to 17:00.
    public static let `default` = Self(start: 9 * 60, end: 17 * 60, days: .mondayToFriday)

    /// Each day's blocks, from Sunday to Saturday.
    private var week = [[Block]](repeating: [], count: 7)

    /// The blocks of each day, by its `Calendar` weekday number. The days left out are days off.
    public init(_ blocks: [Int: [Block]] = [:]) {
        for (weekday, blocks) in blocks {
            self[weekday: weekday] = blocks
        }
    }

    /// The same block on each of the chosen days.
    public init(start: Int, end: Int, days: DaysOfWeek) {
        for weekday in 1...7 where days.contains(DaysOfWeek(weekday: weekday)) {
            self[weekday: weekday] = [Block(start: start, end: end)]
        }
    }

    /// The blocks of the day with this `Calendar` weekday number, in the order they were added.
    public subscript(weekday weekday: Int) -> [Block] {
        get { week[weekday - 1] }
        set { week[weekday - 1] = newValue }
    }

    private var blockCount: Int {
        week.reduce(0) { $0 + $1.count }
    }

    /// Whether a block can be removed, which it can't when it's the week's last: hours without blocks read back as
    /// the default, Monday to Friday from 9:00 to 17:00, which would silently replace the person's own, and without a
    /// block reminders would never come back.
    public var canRemoveBlock: Bool {
        blockCount > 1
    }

    /// Adds a block after a day's last one: an hour long, starting an hour after that one ends, so 14:00 to 15:00
    /// follows 9:00 to 13:00. Past midnight the times go round the clock. A day off gets 9:00 to 17:00.
    public mutating func addBlock(on weekday: Int) {
        let block = self[weekday: weekday].last.map {
            Block(start: ($0.end + 60) % (24 * 60), end: ($0.end + 2 * 60) % (24 * 60))
        }
        self[weekday: weekday].append(block ?? Block(start: 9 * 60, end: 17 * 60))
    }

    /// Removes the block at `index` among a day's blocks. Nothing is removed when there's no block there, as when the
    /// hours changed since Settings showed them, or when `canRemoveBlock` is false.
    public mutating func removeBlock(at index: Int, on weekday: Int) {
        guard canRemoveBlock, self[weekday: weekday].indices.contains(index) else { return }
        self[weekday: weekday].remove(at: index)
    }

    /// The time of day, in minutes after midnight, until which the blocks that start the day before the day with this
    /// `Calendar` weekday number go on into it, or nil when they all end by midnight. A block that ends at 0:00 ends
    /// as the day begins, and one that lasts 24 hours goes on until the time it started. The day before Sunday is
    /// Saturday, whichever day the person's week starts on.
    public func endOfOvernightHours(on weekday: Int) -> Int? {
        // The blocks that run past midnight all go on from the start of the day, so together they last until the
        // latest of their ends.
        self[weekday: weekday == 1 ? 7 : weekday - 1].filter { $0.runsOvernight && $0.end > 0 }.map(\.end).max()
    }

    /// What Settings says of a day without blocks of its own: "Day off", or, when the blocks of the day before go on
    /// into it, when they end, such as "Until 6:00". A night shift's Saturday morning is working time, and reminders
    /// come then.
    ///
    /// - Parameter locale: An explicit locale for both the text and the time. By default the text uses the app's
    ///   translation, and the time that language with the person's own clock, as in the menu.
    public func dayWithoutBlocksText(on weekday: Int, locale: Locale? = nil) -> String {
        let textLocale = locale ?? .interface
        guard let end = endOfOvernightHours(on: weekday) else { return String(bradipo: "Day off", locale: textLocale) }
        // In the time pickers' format, the short style, which keeps the leading zero that a locale can write, as in
        // "06:00", where `Date.FormatStyle`'s shortened time leaves it out. As a time inside bradipo's text, though,
        // it's in the language of that text with the person's 12- or 24-hour clock, as in the menu, while the pickers
        // are in the person's own locale (see `Locale.own`). Where bradipo's language isn't the person's, it can read
        // differently from the picker that shows the same time in the row of the day before. Like the pickers, it's
        // on a day in GMT, which never changes its clocks.
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        // Setting the locale resets the calendar, so the calendar comes after it.
        formatter.locale = locale ?? .interfaceDates
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .gmt
        let time = formatter.string(from: Date(timeIntervalSinceReferenceDate: TimeInterval(end * 60)))
        return String(bradipo: "Until \(time)", locale: textLocale)
    }

    public func contains(_ date: Date, in calendar: Calendar) -> Bool {
        let today = calendar.startOfDay(for: date)
        if intervals(startingOn: today, in: calendar).contains(where: { $0.contains(date) }) { return true }
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return false }
        return intervals(startingOn: yesterday, in: calendar, overnightOnly: true).contains { $0.contains(date) }
    }

    /// The first moment after `date` at which a block begins or ends, or nil if there are none in the next two weeks.
    ///
    /// Where blocks touch or overlap, such as 9:00 to 13:00 and 13:00 to 17:00, or one day's hours that end as the
    /// next day's begin, a block's start or end is still a boundary, though nothing changes there. Outside working
    /// hours, the next boundary is always the moment they begin, since a block that has begun and not yet ended
    /// would contain `date`.
    public func nextBoundary(after date: Date, in calendar: Calendar) -> Date? {
        let today = calendar.startOfDay(for: date)
        // The blocks that began yesterday can still be going on. A week with a single block can have none one week,
        // when a clock change swallows it, so the search reaches the week after.
        var next: Date?
        for offset in -1...14 {
            guard let day = offset == 0 ? today : calendar.date(byAdding: .day, value: offset, to: today) else {
                continue
            }
            let intervals = intervals(startingOn: day, in: calendar, overnightOnly: offset == -1)
            for interval in intervals where interval.upperBound > date {
                let boundary = interval.lowerBound > date ? interval.lowerBound : interval.upperBound
                next = min(next ?? boundary, boundary)
            }
            // A later day's blocks can beat an overnight end, but they can't begin before this day ends.
            if let next, let endOfDay = calendar.dateInterval(of: .day, for: day)?.end, !(next > endOfDay) {
                return next
            }
        }
        return next
    }

    /// The blocks that start on the day of `day`, as they happen that day.
    private func intervals(startingOn day: Date, in calendar: Calendar,
                           overnightOnly: Bool = false) -> some Sequence<Range<Date>> {
        self[weekday: calendar.component(.weekday, from: day)].lazy.compactMap { block in
            guard !overnightOnly || block.runsOvernight else { return nil }
            return block.interval(startingOn: day, in: calendar)
        }
    }
}

extension WorkingHours: RawRepresentable {
    /// The text that Settings saves: a JSON array of the seven days from Sunday, each an array of its blocks, which
    /// are each a start and an end in minutes after midnight. Monday to Friday from 9:00 to 17:00 is
    /// `[[],[[540,1020]],[[540,1020]],[[540,1020]],[[540,1020]],[[540,1020]],[]]`.
    public var rawValue: String {
        let days = week.map { blocks in "[" + blocks.map { "[\($0.start),\($0.end)]" }.joined(separator: ",") + "]" }
        return "[" + days.joined(separator: ",") + "]"
    }

    /// Reads the text that `rawValue` gives, which a preference edited by hand can garble. A time out of range is
    /// read as the nearest one from 0:00 to 23:59. What isn't a block is left out, as are the days after the
    /// seventh, and a day that isn't a list of blocks is a day off. Without a block, reminders would never come back,
    /// so a week without any is the default.
    public init(rawValue: String) {
        self.init()
        let days = (try? JSONSerialization.jsonObject(with: Data(rawValue.utf8))) as? [Any] ?? []
        for (index, day) in days.prefix(7).enumerated() {
            week[index] = (day as? [Any] ?? []).compactMap { block in
                // JSON booleans also bridge to Int as 0 and 1. A block needs two actual numbers.
                guard let times = block as? [NSNumber], times.count == 2,
                      times.allSatisfy({ CFGetTypeID($0) != CFBooleanGetTypeID() }),
                      let start = times[0] as? Int, let end = times[1] as? Int else { return nil }
                return Block(start: ScheduleLimits.timeOfDay(start), end: ScheduleLimits.timeOfDay(end))
            }
        }
        if blockCount == 0 { self = .default }
    }
}

extension Calendar {
    /// The first moment of the day of `day` at which the clock shows the time, `seconds` after midnight, or later.
    /// When the clocks jump from before the time into the next day, as in Nuuk from 22:59:59 to 0:00, it's the jump,
    /// which is the next day's first moment.
    ///
    /// `Calendar.date(bySettingHour:…)` can't stand in: for a time the clocks skip, it can answer with a moment on
    /// a later day, such as the Monday after Lord Howe Island's clocks jump from 2:00 to 2:30 on a Sunday.
    func firstMoment(showing seconds: Int, fraction: TimeInterval = 0, onDayOf day: Date) -> Date? {
        guard let dayInterval = dateInterval(of: .day, for: day) else { return nil }
        let target = TimeInterval(seconds)
        var from = dayInterval.start
        while from < dayInterval.end {
            // Until the clocks change, the clock moves on with time, so it shows the time that long after `from`.
            // When it already shows a later time, the clocks jumped past the time at `from`. Despite its name,
            // `nextDaylightSavingTimeTransition` reports any change of offset, such as a time zone's new standard time.
            let clock = dateComponents([.hour, .minute, .second], from: from)
            let shown = TimeInterval((clock.hour ?? 0) * 3600 + (clock.minute ?? 0) * 60 + (clock.second ?? 0))
            if target < shown { return from }
            let moment = from.addingTimeInterval(target - shown)
            // Not `change <= moment`: `Date`'s `<=` is new in macOS 27.2, and CI tests on an older macOS.
            guard let change = timeZone.nextDaylightSavingTimeTransition(after: from), !(change > moment) else {
                // Resolve the whole second first: rounding its fraction onto a clock change mustn't move it
                // into a repeated hour. A second skipped by a jump has no fraction to add.
                return min(moment.addingTimeInterval(fraction), dayInterval.end)
            }
            from = change
        }
        return dayInterval.end
    }
}
