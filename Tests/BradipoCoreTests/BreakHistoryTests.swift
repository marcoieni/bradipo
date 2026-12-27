// Testable, for how the timer says the running break started, which only the recorder reads.
@testable import BradipoCore
import Foundation
import Testing

private typealias Entry = BreakHistory.Entry

/// 9:00 on Monday 30 November 2026 in Rome, from which the wall clock of the recorder's tests runs.
private let nine = moment("2026-11-30T09:00:00+01:00")

/// The moment on the wall clock `seconds` after 9:00. Most tests run the timer's clock alongside it, from 0 at 9:00.
private func wallClock(_ seconds: TimeInterval) -> Date {
    nine.addingTimeInterval(seconds)
}

/// A timer and the recorder that watches it, as the app keeps them.
private struct Recorded {
    var timer: BreakTimer
    var recorder = BreakHistory.Recorder()

    /// What one change to the timer adds to the history, found as the app finds it: from the timer before the change
    /// and after it, at `date` on the wall clock.
    @discardableResult
    mutating func entry(at date: Date, of change: (inout BreakTimer) -> Void) -> Entry? {
        let old = timer
        change(&timer)
        return recorder.entry(from: old, to: timer, at: date)
    }
}

// MARK: - Recording

@Test func aBreakThatComesDueIsRecordedOnceItHasRunItsFullLength() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    // A break that starts adds nothing yet, as only its end tells how it went.
    #expect(recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) } == nil)
    #expect(recorded.entry(at: wallClock(22)) { $0.tick(at: 22, activity: .active) } == nil)
    #expect(recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .active) }
        == Entry(start: wallClock(20), end: wallClock(25),
                 outcome: .break(.short, started: .due, ended: .ranFullLength)))
}

@Test func aBreakStartedByHandAndStoppedIsRecordedAsSuch() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    #expect(recorded.entry(at: wallClock(3)) { $0.startBreak(at: 3, activity: .active) } == nil)
    #expect(recorded.entry(at: wallClock(4)) { $0.endBreak(at: 4) }
        == Entry(start: wallClock(3), end: wallClock(4), outcome: .break(.short, started: .byHand, ended: .stopped)))
}

@Test func aBreakStartedByHandJustAsAnotherComesDueIsRecordedAsStartedByHand() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 60, now: 0))
    #expect(recorded.timer.breakKind == .short)
    // The request's own sample reaches the deadline, so the tick inside it starts the break. It's still the long one
    // that was asked for, and started by hand.
    recorded.entry(at: wallClock(20)) { $0.startBreak(.long, at: 20, activity: .active) }
    #expect(recorded.entry(at: wallClock(80)) { $0.tick(at: 80, activity: .active) }
        == Entry(start: wallClock(20), end: wallClock(80),
                 outcome: .break(.long, started: .byHand, ended: .ranFullLength)))
}

@Test func aBreakStartedByHandDuringASnoozeIsRecordedAsStartedByHand() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    recorded.entry(at: wallClock(22)) { $0.snoozeBreak(at: 22) }
    // Someone takes the break 3 seconds into the snooze, before it would come back on its own.
    recorded.entry(at: wallClock(25)) { $0.startBreak(at: 25, activity: .active) }
    #expect(recorded.entry(at: wallClock(30)) { $0.tick(at: 30, activity: .active) }
        == Entry(start: wallClock(25), end: wallClock(30),
                 outcome: .break(.short, started: .byHand, ended: .ranFullLength)))
}

@Test func aLongBreakAskedForWhileLongBreaksAreOffLeavesTheBreakThatComesDueThenRecordedAsDue() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, longBreaksEnabled: false, now: 0))
    // The request's own sample reaches the deadline, so the scheduled short break starts. The timer turns down the
    // long break that was asked for, so nobody started this one by hand.
    recorded.entry(at: wallClock(20)) { $0.startBreak(.long, at: 20, activity: .active) }
    #expect(recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .active) }
        == Entry(start: wallClock(20), end: wallClock(25),
                 outcome: .break(.short, started: .due, ended: .ranFullLength)))
}

@Test func aSnoozedBreakThatAMeetingHoldsAsItComesBackIsStillRecordedAsBackAfterTheSnooze() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    recorded.entry(at: wallClock(22)) { $0.snoozeBreak(at: 22) }
    // The snooze runs out during a call, which holds the break until the call ends, as it holds one that comes due.
    recorded.entry(at: wallClock(32)) { $0.tick(at: 32, activity: .meeting) }
    #expect(recorded.timer.pauseReason == .meeting)
    recorded.entry(at: wallClock(40)) { $0.tick(at: 40, activity: .active) }
    #expect(recorded.entry(at: wallClock(45)) { $0.tick(at: 45, activity: .active) }
        == Entry(start: wallClock(40), end: wallClock(45),
                 outcome: .break(.short, started: .afterSnooze, ended: .ranFullLength)))
}

@Test func aSnoozedBreakThatWaitedOutAGracePeriodIsRecordedAsBackAfterTheSnoozeFromWhenItStarted() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10,
                                              meetingGracePeriod: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    recorded.entry(at: wallClock(22)) { $0.snoozeBreak(at: 22) }
    // The snooze runs out during a call, which holds the break until the call ends at 40. The grace period that starts
    // then adds nothing.
    recorded.entry(at: wallClock(32)) { $0.tick(at: 32, activity: .meeting) }
    #expect(recorded.timer.pauseReason == .meeting)
    #expect(recorded.entry(at: wallClock(40)) { $0.tick(at: 40, activity: .active) } == nil)
    // The break starts once the grace period ends at 50, which is when it's recorded to have started, and it's still
    // the one back after the snooze, as when the call alone holds it.
    recorded.entry(at: wallClock(50)) { $0.tick(at: 50, activity: .active) }
    #expect(recorded.entry(at: wallClock(55)) { $0.tick(at: 55, activity: .active) }
        == Entry(start: wallClock(50), end: wallClock(55),
                 outcome: .break(.short, started: .afterSnooze, ended: .ranFullLength)))
}

@Test func aBreakThatWaitedOutAGracePeriodIsRecordedAsDueFromWhenItStarted() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .meeting) }
    // The call ends at 40, and the grace period that starts then adds nothing.
    #expect(recorded.entry(at: wallClock(40)) { $0.tick(at: 40, activity: .active) } == nil)
    recorded.entry(at: wallClock(50)) { $0.tick(at: 50, activity: .active) }
    #expect(recorded.entry(at: wallClock(55)) { $0.tick(at: 55, activity: .active) }
        == Entry(start: wallClock(50), end: wallClock(55),
                 outcome: .break(.short, started: .due, ended: .ranFullLength)))
}

@Test func aBreakTakenByHandDuringAGracePeriodIsRecordedAsStartedByHand() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .meeting) }
    recorded.entry(at: wallClock(40)) { $0.tick(at: 40, activity: .active) }
    // Someone takes the break 3 seconds into the grace period, before it would start on its own.
    recorded.entry(at: wallClock(43)) { $0.startBreak(at: 43, activity: .active) }
    #expect(recorded.entry(at: wallClock(48)) { $0.tick(at: 48, activity: .active) }
        == Entry(start: wallClock(43), end: wallClock(48),
                 outcome: .break(.short, started: .byHand, ended: .ranFullLength)))
}

@Test func aSnoozedBreakAndTheOneThatComesBackAfterTheSnoozeAreRecordedEach() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    #expect(recorded.entry(at: wallClock(22)) { $0.snoozeBreak(at: 22) }
        == Entry(start: wallClock(20), end: wallClock(22), outcome: .break(.short, started: .due, ended: .snoozed)))
    #expect(recorded.entry(at: wallClock(32)) { $0.tick(at: 32, activity: .active) } == nil)
    #expect(recorded.entry(at: wallClock(37)) { $0.tick(at: 37, activity: .active) }
        == Entry(start: wallClock(32), end: wallClock(37),
                 outcome: .break(.short, started: .afterSnooze, ended: .ranFullLength)))
}

@Test func aBreakThatAPauseSnoozesIsRecordedAsSnoozed() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    // Pausing reminders during a break, as a link can, snoozes the break before the pause starts.
    #expect(recorded.entry(at: wallClock(22)) { $0.pause(until: nil, at: 22) }
        == Entry(start: wallClock(20), end: wallClock(22), outcome: .break(.short, started: .due, ended: .snoozed)))
}

@Test func aBreakSnoozedOutsideWorkingHoursIsRecordedAsSnoozedThoughNoSnoozeFollows() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    recorded.entry(at: wallClock(0)) { $0.startBreak(at: 0, activity: .active, withinWorkingHours: false) }
    // The timer is left as a stop leaves it, with no snooze running, so only the call tells it was a snooze.
    #expect(recorded.entry(at: wallClock(2)) { $0.snoozeBreak(at: 2) }
        == Entry(start: wallClock(0), end: wallClock(2), outcome: .break(.short, started: .byHand, ended: .snoozed)))
    #expect(!recorded.timer.isSnoozed)
    // So the next break comes due a full work interval after working hours begin, rather than back after a snooze.
    recorded.entry(at: wallClock(100)) { $0.tick(at: 100, activity: .active) }
    recorded.entry(at: wallClock(120)) { $0.tick(at: 120, activity: .active) }
    #expect(recorded.timer.runningBreakStart == .due)
}

@Test func aBreakThatTimeAwayEndsIsRecordedAsEndedByTimeAway() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    #expect(recorded.entry(at: wallClock(22)) { $0.tick(at: 22, activity: .unavailable) }
        == Entry(start: wallClock(20), end: wallClock(22), outcome: .break(.short, started: .due, ended: .timeAway)))
    // Coming back starts a work interval, which adds nothing.
    #expect(recorded.entry(at: wallClock(100)) { $0.tick(at: 100, activity: .active) } == nil)
}

@Test func aBreakThatTimeAwayEndsAfterItsFullLengthIsStillRecordedAsEndedByTimeAway() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    // With nothing to show the seconds, the next tick can come only as the screen locks, after the break's 5 seconds.
    // The timer reports no finish for it, as the break didn't end by running its length.
    #expect(recorded.entry(at: wallClock(30)) { $0.tick(at: 30, activity: .unavailable) }
        == Entry(start: wallClock(20), end: wallClock(30), outcome: .break(.short, started: .due, ended: .timeAway)))
}

@Test func aLongBreakIsRecordedAsLongThoughAShortOneIsNextOnceItEnds() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 60,
                                              shortBreaksBeforeLongBreak: 1, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .active) }
    recorded.entry(at: wallClock(45)) { $0.tick(at: 45, activity: .active) }
    #expect(recorded.entry(at: wallClock(105)) { $0.tick(at: 105, activity: .active) }
        == Entry(start: wallClock(45), end: wallClock(105),
                 outcome: .break(.long, started: .due, ended: .ranFullLength)))
    #expect(recorded.timer.breakKind == .short)
}

@Test func restartingTheTimerDuringABreakRecordsNothingAndTheBreakKeepsItsStart() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    #expect(recorded.entry(at: wallClock(23)) { $0.restart(at: 23) } == nil)
    // It's the same break at its full length again, so it runs from 20 s on the wall clock to 28 s.
    #expect(recorded.entry(at: wallClock(28)) { $0.tick(at: 28, activity: .active) }
        == Entry(start: wallClock(20), end: wallClock(28),
                 outcome: .break(.short, started: .due, ended: .ranFullLength)))
}

@Test func aStopThatTheTimerTurnsDownRecordsNothing() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    // The break has run out by the time of the click, so the timer leaves it for the next tick to finish, and it's
    // recorded once, as having run its full length.
    #expect(recorded.entry(at: wallClock(25)) { $0.endBreak(at: 25) } == nil)
    #expect(recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .active) }
        == Entry(start: wallClock(20), end: wallClock(25),
                 outcome: .break(.short, started: .due, ended: .ranFullLength)))
}

@Test func aBreakThatWasRunningBeforeTheRecorderWasMadeIsNotRecorded() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    // As after clearing the history during a break, the recorder never saw the break start, so it can't tell when
    // it did.
    var recorded = Recorded(timer: timer)
    #expect(recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .active) } == nil)
    // The breaks after it are recorded as usual.
    recorded.entry(at: wallClock(45)) { $0.tick(at: 45, activity: .active) }
    #expect(recorded.entry(at: wallClock(50)) { $0.tick(at: 50, activity: .active) } != nil)
}

@Test func timeAwayDuringASnoozeMakesTheSnoozedBreakComeDue() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    recorded.entry(at: wallClock(22)) { $0.snoozeBreak(at: 22) }
    // The countdown starts over after time away as long as a short break, which ends the snooze, so the break that
    // comes a full work interval later didn't come back after one.
    recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .unavailable) }
    recorded.entry(at: wallClock(30)) { $0.tick(at: 30, activity: .active) }
    recorded.entry(at: wallClock(50)) { $0.tick(at: 50, activity: .active) }
    #expect(recorded.timer.runningBreakStart == .due)
}

@Test func timeAwayShorterThanAShortBreakRecordsNothingAndASnoozedBreakStillComesBackAfterIt() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0))
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .active) }
    recorded.entry(at: wallClock(22)) { $0.snoozeBreak(at: 22) }
    // The screen is locked for 4 of the snooze's 10 seconds, a second short of the break's 5.
    #expect(recorded.entry(at: wallClock(25)) { $0.tick(at: 25, activity: .unavailable) } == nil)
    #expect(recorded.entry(at: wallClock(29)) { $0.tick(at: 29, activity: .active) } == nil)
    // The 7 seconds that were left run out at 36 s, so the snooze goes on to its break.
    recorded.entry(at: wallClock(36)) { $0.tick(at: 36, activity: .active) }
    #expect(recorded.timer.runningBreakStart == .afterSnooze)
}

/// A timer with one short break before each long one, whose short break has just been stopped, so the long break is
/// next. Time away is measured on a continuous clock that an earlier sleep put 1000 s ahead of `now`.
private func longBreakNext() -> Recorded {
    var recorded = Recorded(timer: BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                                              shortBreaksBeforeLongBreak: 1, now: 0))
    recorded.entry(at: wallClock(0)) { $0.startBreak(at: 0, activity: .active, continuousTime: 1000) }
    recorded.entry(at: wallClock(9)) { $0.endBreak(at: 9) }
    return recorded
}

@Test func timeAwayThatCountsAsTheLongBreakIsRecordedFromWhenThePersonLeft() {
    var recorded = longBreakNext()
    #expect(recorded.timer.breakKind == .long)
    #expect(recorded.entry(at: wallClock(40)) {
        $0.tick(at: 40, activity: .unavailable, continuousTime: 1040)
    } == nil)
    // The lid stays closed for an hour. `now` stands still while the Mac sleeps, and the continuous clock counts the
    // sleep, so the time away is 3601 s, and it began 3601 s before the return on the wall clock.
    #expect(recorded.entry(at: wallClock(3641)) { $0.tick(at: 41, activity: .active, continuousTime: 4641) }
        == Entry(start: wallClock(40), end: wallClock(3641), outcome: .timeAwayCountedAsLongBreak))
    #expect(recorded.timer.breakKind == .short)
    // A tick after the return adds nothing more.
    #expect(recorded.entry(at: wallClock(3642)) { $0.tick(at: 42, activity: .active, continuousTime: 4642) } == nil)
}

@Test func timeAwayShorterThanTheLongBreakRecordsNothing() {
    var recorded = longBreakNext()
    recorded.entry(at: wallClock(40)) { $0.tick(at: 40, activity: .unavailable, continuousTime: 1040) }
    // A second short of the long break's 5 minutes.
    #expect(recorded.entry(at: wallClock(339)) { $0.tick(at: 339, activity: .active, continuousTime: 1339) } == nil)
    #expect(recorded.timer.breakKind == .long)
}

@Test func timeAwayWhileAShortBreakIsNextRecordsNothing() {
    var recorded = Recorded(timer: BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                                              shortBreaksBeforeLongBreak: 2, now: 0))
    // An hour away doesn't take the long break early, so the timer doesn't count it, and neither does the history.
    recorded.entry(at: wallClock(20)) { $0.tick(at: 20, activity: .unavailable) }
    #expect(recorded.entry(at: wallClock(3620)) { $0.tick(at: 3620, activity: .active) } == nil)
}

@Test func timeAwayThatCountsAsTheLongBreakWhileRemindersArePausedIsRecorded() {
    var recorded = longBreakNext()
    recorded.entry(at: wallClock(20)) { $0.setManuallyPaused(true, at: 20) }
    // The timer counts the time away whatever the pause, so the history records what the timer did.
    recorded.entry(at: wallClock(30)) { $0.tick(at: 30, activity: .unavailable, continuousTime: 1030) }
    #expect(recorded.entry(at: wallClock(3630)) { $0.tick(at: 3630, activity: .active, continuousTime: 4630) }
        == Entry(start: wallClock(30), end: wallClock(3630), outcome: .timeAwayCountedAsLongBreak))
}

@Test func aBreakStartedByHandOnReturningFromTimeAwayThatCountsAsTheLongBreakIsRecordedToo() {
    var recorded = longBreakNext()
    recorded.entry(at: wallClock(30)) { $0.tick(at: 30, activity: .unavailable, continuousTime: 1030) }
    // The request's own sample is the first since the hour away, so this one call counts the time away and starts a
    // break. The time away is recorded now, and the break once it ends.
    #expect(recorded.entry(at: wallClock(3630)) {
        $0.startBreak(at: 31, activity: .active, continuousTime: 4630)
    } == Entry(start: wallClock(30), end: wallClock(3630), outcome: .timeAwayCountedAsLongBreak))
    #expect(recorded.entry(at: wallClock(3640)) { $0.tick(at: 41, activity: .active, continuousTime: 4640) }
        == Entry(start: wallClock(3630), end: wallClock(3640),
                 outcome: .break(.short, started: .byHand, ended: .ranFullLength)))
}

@Test func timeAwayThatBeganBeforeTheRecorderWasMadeIsNotRecordedAsTheLongBreak() {
    var timer = longBreakNext().timer
    timer.tick(at: 40, activity: .unavailable, continuousTime: 1040)
    // As after turning the history on, or clearing it, while the timer was still away: like a break that was running
    // then, the time away began before, so the recorder never saw it begin.
    var recorded = Recorded(timer: timer)
    #expect(recorded.entry(at: wallClock(3641)) { $0.tick(at: 41, activity: .active, continuousTime: 4641) } == nil)
    // The timer counted it all the same.
    #expect(recorded.timer.breakKind == .short)
    // Time away after it is recorded as usual, once the short break makes the long break next again.
    recorded.entry(at: wallClock(3650)) { $0.startBreak(at: 50, activity: .active, continuousTime: 4650) }
    recorded.entry(at: wallClock(3655)) { $0.endBreak(at: 55) }
    recorded.entry(at: wallClock(3660)) { $0.tick(at: 60, activity: .unavailable, continuousTime: 4660) }
    #expect(recorded.entry(at: wallClock(7260)) { $0.tick(at: 61, activity: .active, continuousTime: 8260) }
        == Entry(start: wallClock(3660), end: wallClock(7260), outcome: .timeAwayCountedAsLongBreak))
}

// MARK: - Days

/// A break that ran from `start` to `end`, came due, and ended as `ended` says.
private func shortBreak(_ start: String, _ end: String, ended: BreakEnd) -> Entry {
    Entry(start: moment(start), end: moment(end), outcome: .break(.short, started: .due, ended: ended))
}

@Test func eachDayCountsTheBreaksThatStartedOnItByHowTheyEnded() {
    let history = BreakHistory(entries: [
        shortBreak("2026-11-29T10:00:00+01:00", "2026-11-29T10:02:00+01:00", ended: .ranFullLength),
        shortBreak("2026-11-30T09:20:00+01:00", "2026-11-30T09:22:00+01:00", ended: .ranFullLength),
        shortBreak("2026-11-30T09:44:00+01:00", "2026-11-30T09:46:00+01:00", ended: .ranFullLength),
        shortBreak("2026-11-30T10:06:00+01:00", "2026-11-30T10:07:00+01:00", ended: .stopped),
        shortBreak("2026-11-30T10:27:00+01:00", "2026-11-30T10:27:10+01:00", ended: .snoozed),
        shortBreak("2026-11-30T10:29:10+01:00", "2026-11-30T10:30:00+01:00", ended: .timeAway),
        Entry(start: moment("2026-11-30T12:30:00+01:00"), end: moment("2026-11-30T13:30:00+01:00"),
              outcome: .timeAwayCountedAsLongBreak),
    ])
    let days = history.recentDays(2, at: moment("2026-11-30T15:00:00+01:00"), in: rome)
    #expect(days.count == 2)

    // Monday, today, comes first.
    #expect(days[0].start == moment("2026-11-30T00:00:00+01:00"))
    #expect(days[0].ranFullLength == 2)
    #expect(days[0].stopped == 1)
    #expect(days[0].snoozed == 1)
    #expect(days[0].endedByTimeAway == 1)
    #expect(days[0].timeAwayCountedAsLongBreak == 1)
    // No break ran during the hour away, so it isn't among the breaks.
    #expect(days[0].breaks == 5)

    #expect(days[1].start == moment("2026-11-29T00:00:00+01:00"))
    #expect(days[1].ranFullLength == 1)
    #expect(days[1].breaks == 1)
}

@Test func theDaysGoBackFromTheDayOfTheMomentOneByOne() {
    let days = BreakHistory().recentDays(7, at: moment("2026-11-30T15:00:00+01:00"), in: rome)
    #expect(days.map(\.start) == [
        moment("2026-11-30T00:00:00+01:00"), moment("2026-11-29T00:00:00+01:00"), moment("2026-11-28T00:00:00+01:00"),
        moment("2026-11-27T00:00:00+01:00"), moment("2026-11-26T00:00:00+01:00"), moment("2026-11-25T00:00:00+01:00"),
        moment("2026-11-24T00:00:00+01:00"),
    ])
    // An empty history has days all the same, with nothing in them.
    #expect(days[0].breaks == 0)
    #expect(days[0].timeAwayCountedAsLongBreak == 0)
}

@Test func aBreakAcrossMidnightCountsOnTheDayItStarted() {
    let history = BreakHistory(entries: [
        shortBreak("2026-11-30T23:59:00+01:00", "2026-12-01T00:01:00+01:00", ended: .ranFullLength),
    ])
    let days = history.recentDays(2, at: moment("2026-12-01T10:00:00+01:00"), in: rome)
    #expect(days[0].breaks == 0)
    #expect(days[1].breaks == 1)
}

@Test func aNightAwayThatCountsAsTheLongBreakCountsOnTheEveningItBegan() {
    // The timer counts it as the person is back in the morning, but it began the evening before.
    let history = BreakHistory(entries: [
        Entry(start: moment("2026-11-30T18:30:00+01:00"), end: moment("2026-12-01T08:55:00+01:00"),
              outcome: .timeAwayCountedAsLongBreak),
    ])
    let days = history.recentDays(2, at: moment("2026-12-01T10:00:00+01:00"), in: rome)
    #expect(days[0].timeAwayCountedAsLongBreak == 0)
    #expect(days[1].timeAwayCountedAsLongBreak == 1)
}

@Test func entriesCountOnTheirDaysInWhateverOrderTheyCame() {
    // The clock was set back an hour during the morning, so a break recorded later started earlier, and one that's
    // in the history already starts later than the moment the days are counted at.
    let history = BreakHistory(entries: [
        shortBreak("2026-11-30T11:00:00+01:00", "2026-11-30T11:02:00+01:00", ended: .ranFullLength),
        shortBreak("2026-11-29T16:00:00+01:00", "2026-11-29T16:02:00+01:00", ended: .stopped),
        shortBreak("2026-11-30T10:30:00+01:00", "2026-11-30T10:32:00+01:00", ended: .ranFullLength),
        // A day that's still to come isn't one of the days counted.
        shortBreak("2026-12-01T09:00:00+01:00", "2026-12-01T09:02:00+01:00", ended: .snoozed),
    ])
    let days = history.recentDays(2, at: moment("2026-11-30T10:45:00+01:00"), in: rome)
    #expect(days[0].ranFullLength == 2)
    #expect(days[0].snoozed == 0)
    #expect(days[1].stopped == 1)
}

@Test func aDayOf23HoursHoldsEachOfItsBreaks() {
    // Rome's clocks go forward from 2:00 to 3:00 on Sunday 29 March 2026.
    let history = BreakHistory(entries: [
        shortBreak("2026-03-28T23:59:59+01:00", "2026-03-29T00:01:00+01:00", ended: .ranFullLength),
        shortBreak("2026-03-29T00:00:00+01:00", "2026-03-29T00:02:00+01:00", ended: .ranFullLength),
        shortBreak("2026-03-29T23:59:59+02:00", "2026-03-30T00:01:00+02:00", ended: .ranFullLength),
        shortBreak("2026-03-30T00:00:00+02:00", "2026-03-30T00:02:00+02:00", ended: .ranFullLength),
    ])
    let days = history.recentDays(3, at: moment("2026-03-30T12:00:00+02:00"), in: rome)
    #expect(days.map(\.start) == [
        moment("2026-03-30T00:00:00+02:00"), moment("2026-03-29T00:00:00+01:00"), moment("2026-03-28T00:00:00+01:00"),
    ])
    #expect(days[0].breaks == 1)
    // Going back 24 hours from Monday's start would land on Saturday at 23:00, and leave Sunday out.
    #expect(days[1].breaks == 2)
    #expect(days[2].breaks == 1)
}

@Test func aDayOf25HoursHoldsEachOfItsBreaks() {
    // Rome's clocks go back from 3:00 to 2:00 on Sunday 25 October 2026, so 2:30 comes twice.
    let history = BreakHistory(entries: [
        shortBreak("2026-10-25T02:30:00+02:00", "2026-10-25T02:32:00+02:00", ended: .ranFullLength),
        shortBreak("2026-10-25T02:30:00+01:00", "2026-10-25T02:32:00+01:00", ended: .stopped),
        shortBreak("2026-10-25T23:59:59+01:00", "2026-10-26T00:01:00+01:00", ended: .snoozed),
        shortBreak("2026-10-26T00:00:00+01:00", "2026-10-26T00:02:00+01:00", ended: .ranFullLength),
    ])
    let days = history.recentDays(3, at: moment("2026-10-26T12:00:00+01:00"), in: rome)
    #expect(days.map(\.start) == [
        moment("2026-10-26T00:00:00+01:00"), moment("2026-10-25T00:00:00+02:00"), moment("2026-10-24T00:00:00+02:00"),
    ])
    #expect(days[0].breaks == 1)
    #expect(days[1].ranFullLength == 1)
    #expect(days[1].stopped == 1)
    #expect(days[1].snoozed == 1)
    #expect(days[2].breaks == 0)
}

@Test func aDayThatBeginsLateStartsAtItsFirstMoment() {
    // In Santiago, Sunday 6 September 2026 begins at 1:00, as the clocks go from 23:59:59 on Saturday to 1:00.
    let santiago = calendar(in: "America/Santiago")
    let history = BreakHistory(entries: [
        shortBreak("2026-09-05T23:59:59-04:00", "2026-09-06T01:01:00-03:00", ended: .ranFullLength),
        shortBreak("2026-09-06T01:00:00-03:00", "2026-09-06T01:02:00-03:00", ended: .stopped),
    ])
    let days = history.recentDays(2, at: moment("2026-09-06T12:00:00-03:00"), in: santiago)
    #expect(days.map(\.start) == [moment("2026-09-06T01:00:00-03:00"), moment("2026-09-05T00:00:00-04:00")])
    #expect(days[0].stopped == 1)
    #expect(days[0].ranFullLength == 0)
    #expect(days[1].ranFullLength == 1)
}

@Test func theDaysAreThoseOfTheTimeZoneTheHistoryIsReadIn() {
    // 23:30 on Monday in Rome is 7:30 on Tuesday in Tokyo. The history keeps the moment, so after a flight to Tokyo
    // the break counts on Tuesday there.
    let history = BreakHistory(entries: [
        shortBreak("2026-11-30T23:30:00+01:00", "2026-11-30T23:32:00+01:00", ended: .ranFullLength),
    ])
    let days = history.recentDays(2, at: moment("2026-12-01T12:00:00+09:00"), in: calendar(in: "Asia/Tokyo"))
    #expect(days[0].start == moment("2026-12-01T00:00:00+09:00"))
    #expect(days[0].breaks == 1)
    #expect(days[1].breaks == 0)
}

// MARK: - Keeping

@Test func addingAnEntryLeavesOutThoseThatStartedBeforeTheOldestDayListed() {
    var history = BreakHistory(entries: [
        // Monday 30 November lists the days back to Tuesday 24 November: a second before it begins, and as it does.
        shortBreak("2026-11-23T23:59:59+01:00", "2026-11-24T00:01:00+01:00", ended: .ranFullLength),
        shortBreak("2026-11-24T00:00:00+01:00", "2026-11-24T00:02:00+01:00", ended: .stopped),
        // Recorded before the clock was set back, so it starts after the change. It stays.
        shortBreak("2027-01-15T09:00:00+01:00", "2027-01-15T09:02:00+01:00", ended: .snoozed),
    ])
    let new = shortBreak("2026-11-30T10:58:00+01:00", "2026-11-30T11:00:00+01:00", ended: .timeAway)
    history.add(new, at: moment("2026-11-30T11:00:00+01:00"), in: rome)
    #expect(history.entries == [
        shortBreak("2026-11-24T00:00:00+01:00", "2026-11-24T00:02:00+01:00", ended: .stopped),
        shortBreak("2027-01-15T09:00:00+01:00", "2027-01-15T09:02:00+01:00", ended: .snoozed),
        new,
    ])
}

@Test func theOldestDayListedIsKeptWholeAlsoWhenTheClocksGoBack() {
    // Late on Friday 30 October, the oldest day listed is Saturday 24 October, which began in summer time. The clocks
    // went back an hour on Sunday 25 October, so going back 7 times 24 hours would leave out its first half hour.
    var history = BreakHistory(entries: [
        shortBreak("2026-10-23T23:59:59+02:00", "2026-10-24T00:01:00+02:00", ended: .ranFullLength),
        shortBreak("2026-10-24T00:10:00+02:00", "2026-10-24T00:12:00+02:00", ended: .stopped),
    ])
    let new = shortBreak("2026-10-30T23:28:00+01:00", "2026-10-30T23:30:00+01:00", ended: .ranFullLength)
    history.add(new, at: moment("2026-10-30T23:30:00+01:00"), in: rome)
    #expect(history.entries == [
        shortBreak("2026-10-24T00:10:00+02:00", "2026-10-24T00:12:00+02:00", ended: .stopped),
        new,
    ])
    #expect(history.recentDays(BreakHistory.dayCount, at: moment("2026-10-30T23:30:00+01:00"), in: rome)
        .last?.stopped == 1)
}

@Test func anEntryThatStartedBeforeTheOldestDayListedIsNotAddedEither() {
    var history = BreakHistory()
    // A week away that ended on Monday 30 November, as the timer counts time away as the long break only on return.
    // So can a break during which the clock is set days ahead.
    let away = Entry(start: moment("2026-11-23T11:00:00+01:00"), end: moment("2026-11-30T11:00:00+01:00"),
                     outcome: .timeAwayCountedAsLongBreak)
    history.add(away, at: moment("2026-11-30T11:00:00+01:00"), in: rome)
    #expect(history.entries.isEmpty)
    // From the first moment of the oldest day listed, it's kept, as an entry that's already there would be.
    let kept = Entry(start: moment("2026-11-24T00:00:00+01:00"), end: moment("2026-11-30T11:00:00+01:00"),
                     outcome: .timeAwayCountedAsLongBreak)
    history.add(kept, at: moment("2026-11-30T11:00:00+01:00"), in: rome)
    #expect(history.entries == [kept])
}

@Test func addingAnEntryPastTheMostThatTheHistoryKeepsLeavesOutTheOneAddedEarliest() {
    // Without snoozes or breaks started by hand, a break after every 20 minutes of work, around the clock for the days
    // that the history keeps, fits with room to spare.
    #expect(BreakHistory.maximumEntryCount
        > Int(Double(BreakHistory.dayCount) * 24 * 60 * 60 / BreakTimer.defaultWorkDuration))
    // As many breaks as it keeps, one every 2 seconds, as a second of work and a second of break add them, all
    // within the days it keeps.
    let first = moment("2026-11-30T09:00:00Z")
    let full = (0..<BreakHistory.maximumEntryCount).map { index in
        let start = first.addingTimeInterval(Double(index) * 2)
        return Entry(start: start, end: start.addingTimeInterval(1),
                     outcome: .break(.short, started: .due, ended: .ranFullLength))
    }
    var history = BreakHistory(entries: full)
    // Added last, though it starts before every other, as after the clock was set back. It's the order they were
    // added in that counts, so the entry that goes is the one added first.
    let new = shortBreak("2026-11-30T08:00:00Z", "2026-11-30T08:02:00Z", ended: .stopped)
    history.add(new, at: moment("2026-12-01T09:00:00Z"), in: rome)
    #expect(history.entries.count == BreakHistory.maximumEntryCount)
    #expect(history.entries.first == full[1])
    #expect(history.entries.last == new)
}

@Test func anEntryThatIsNotAddedStillBringsAHistoryWithMoreThanTheMostBackToIt() {
    // 3 more breaks than the history keeps, as another version could have saved, one every 2 seconds, all within the
    // days it keeps.
    let first = moment("2026-11-30T09:00:00Z")
    let tooMany = (0..<BreakHistory.maximumEntryCount + 3).map { index in
        let start = first.addingTimeInterval(Double(index) * 2)
        return Entry(start: start, end: start.addingTimeInterval(1),
                     outcome: .break(.short, started: .due, ended: .ranFullLength))
    }
    var history = BreakHistory(entries: tooMany)
    // Time away that began 11 days before the return, so it isn't added.
    history.add(Entry(start: moment("2026-11-20T09:00:00Z"), end: moment("2026-12-01T09:00:00Z"),
                      outcome: .timeAwayCountedAsLongBreak),
                at: moment("2026-12-01T09:00:00Z"), in: rome)
    #expect(history.entries.count == BreakHistory.maximumEntryCount)
    #expect(history.entries.first == tooMany[3])
    #expect(history.entries.last == tooMany.last)
}

@Test func anEntryThatStartedBeforeTheOldestDayListedIsLeftOutWithNothingAdded() {
    // A break 9 days before Monday 30 November, which lists the days back to Tuesday 24 November, as when reminders
    // were paused since and no break ended to leave it out.
    var history = BreakHistory(entries: [
        shortBreak("2026-11-21T10:00:00+01:00", "2026-11-21T10:02:00+01:00", ended: .ranFullLength),
        shortBreak("2026-11-30T09:20:00+01:00", "2026-11-30T09:22:00+01:00", ended: .stopped),
    ])
    // It says it left one out, so the store saves what's left.
    let leftOut = history.leaveOutOldEntries(at: moment("2026-11-30T11:00:00+01:00"), in: rome)
    #expect(leftOut)
    #expect(history.entries == [shortBreak("2026-11-30T09:20:00+01:00", "2026-11-30T09:22:00+01:00", ended: .stopped)])
}

@Test func anEntryFromTheFirstMomentOfTheOldestDayListedIsKept() {
    // Late on Sunday 6 December, the oldest day listed is Monday 30 November, which the break started on.
    var history = BreakHistory(entries: [
        shortBreak("2026-11-30T00:00:00+01:00", "2026-11-30T00:02:00+01:00", ended: .ranFullLength),
    ])
    // It says it left out none, so the store has nothing to save.
    let leftOutOnSunday = history.leaveOutOldEntries(at: moment("2026-12-06T23:59:59+01:00"), in: rome)
    #expect(!leftOutOnSunday)
    #expect(history.entries.count == 1)
    // A second later, Monday 7 December lists the days back to Tuesday 1 December.
    let leftOutOnMonday = history.leaveOutOldEntries(at: moment("2026-12-07T00:00:00+01:00"), in: rome)
    #expect(leftOutOnMonday)
    #expect(history.entries.isEmpty)
}

@Test func anEntryThatStartsAfterTheMomentIsKept() {
    // Recorded before the clock was set back, so it starts after the moment the old entries are left out at.
    var history = BreakHistory(entries: [
        shortBreak("2027-01-15T09:00:00+01:00", "2027-01-15T09:02:00+01:00", ended: .snoozed),
    ])
    let leftOut = history.leaveOutOldEntries(at: moment("2026-11-30T11:00:00+01:00"), in: rome)
    #expect(!leftOut)
    #expect(history.entries.count == 1)
}

// MARK: - Saving

@Test func theHistoryReadsBackWhatItSaved() {
    let history = BreakHistory(entries: [
        Entry(start: moment("2026-11-30T09:20:00+01:00"), end: moment("2026-11-30T09:22:00+01:00"),
              outcome: .break(.short, started: .due, ended: .ranFullLength)),
        Entry(start: moment("2026-11-30T09:40:00+01:00"), end: moment("2026-11-30T09:45:00+01:00"),
              outcome: .break(.long, started: .byHand, ended: .stopped)),
        Entry(start: moment("2026-11-30T10:05:00+01:00"), end: moment("2026-11-30T10:05:30+01:00"),
              outcome: .break(.short, started: .afterSnooze, ended: .snoozed)),
        Entry(start: moment("2026-11-30T10:07:30+01:00"), end: moment("2026-11-30T10:08:00+01:00"),
              outcome: .break(.short, started: .afterSnooze, ended: .timeAway)),
        Entry(start: moment("2026-11-30T12:00:00+01:00"), end: moment("2026-11-30T13:00:00+01:00"),
              outcome: .timeAwayCountedAsLongBreak),
        // The clock was set back during this one, so it ends before it starts.
        Entry(start: moment("2026-11-30T14:00:00+01:00"), end: moment("2026-11-30T13:01:00+01:00"),
              outcome: .break(.short, started: .due, ended: .ranFullLength)),
    ])
    #expect(BreakHistory(savedData: history.savedData) == history)
}

@Test func aSavedMomentIsRoundedDownToItsSecondSoItStaysOnItsDay() {
    // The last moment Date can tell apart from midnight. In seconds since 1970 it already reads as midnight.
    let midnight = moment("2026-12-01T00:00:00+01:00")
    let justBefore = Date(timeIntervalSinceReferenceDate: midnight.timeIntervalSinceReferenceDate.nextDown)
    let history = BreakHistory(entries: [
        Entry(start: justBefore, end: moment("2026-12-01T00:01:59.750+01:00"),
              outcome: .break(.short, started: .due, ended: .ranFullLength)),
    ])
    let saved = BreakHistory(savedData: history.savedData)
    #expect(saved.entries == [
        Entry(start: moment("2026-11-30T23:59:59+01:00"), end: moment("2026-12-01T00:01:59+01:00"),
              outcome: .break(.short, started: .due, ended: .ranFullLength)),
    ])
    // Rounded to the nearest second, the start would be Tuesday's first moment.
    #expect(saved.recentDays(2, at: moment("2026-12-01T10:00:00+01:00"), in: rome)[1].breaks == 1)
}

@Test func theHistoryReadsTheFormItsSavedIn() {
    // What a version that's already out saved has to read the same in later ones. 1796025600 is 9:00 on Monday
    // 30 November 2026 in Rome.
    let saved = Data("""
        {"version":1,"entries":[[1796025600,1796025720,"short","due","full"],\
        [1796026800,1796027100,"long","hand","stop"],[1796027800,1796027810,"short","snooze","snooze"],\
        [1796027900,1796027950,"short","due","away"],[1796032800,1796036400,"away"]]}
        """.utf8)
    #expect(BreakHistory(savedData: saved).entries == [
        Entry(start: moment("2026-11-30T09:00:00+01:00"), end: moment("2026-11-30T09:02:00+01:00"),
              outcome: .break(.short, started: .due, ended: .ranFullLength)),
        Entry(start: moment("2026-11-30T09:20:00+01:00"), end: moment("2026-11-30T09:25:00+01:00"),
              outcome: .break(.long, started: .byHand, ended: .stopped)),
        Entry(start: moment("2026-11-30T09:36:40+01:00"), end: moment("2026-11-30T09:36:50+01:00"),
              outcome: .break(.short, started: .afterSnooze, ended: .snoozed)),
        Entry(start: moment("2026-11-30T09:38:20+01:00"), end: moment("2026-11-30T09:39:10+01:00"),
              outcome: .break(.short, started: .due, ended: .timeAway)),
        Entry(start: moment("2026-11-30T11:00:00+01:00"), end: moment("2026-11-30T12:00:00+01:00"),
              outcome: .timeAwayCountedAsLongBreak),
    ])
}

@Test func missingOrDamagedDataIsAnEmptyHistory() {
    #expect(BreakHistory(savedData: nil).entries.isEmpty)
    #expect(BreakHistory(savedData: Data()).entries.isEmpty)
    #expect(BreakHistory(savedData: Data("not a history".utf8)).entries.isEmpty)
    // Entries without the version around them, and a version without entries.
    #expect(BreakHistory(savedData: Data(#"[[1796025600,1796025720,"short","due","full"]]"#.utf8)).entries.isEmpty)
    #expect(BreakHistory(savedData: Data(#"{"version":1}"#.utf8)).entries.isEmpty)
}

@Test func dataThatALaterVersionSavedInANewFormIsAnEmptyHistory() {
    // A later version that saves its history in another form says so by its version. This one can't tell what the
    // entries mean then, even ones that look like its own.
    let saved = Data(#"{"version":2,"entries":[[1796025600,1796025720,"short","due","full"]]}"#.utf8)
    #expect(BreakHistory(savedData: saved).entries.isEmpty)
}

@Test func anEntryThatThisVersionCantReadIsLeftOutAndTheOthersKept() {
    // Such as entries of a kind or an end that a later version adds, or one that's damaged.
    let saved = Data("""
        {"version":1,"entries":[[1796025600,1796025720,"short","due","full"],[1796026000,1796026100,"nap"],\
        [1796026200,1796026300,"short","due","dozed"],[1796026400,"short"],"damaged",\
        [1796032800,1796036400,"away"]]}
        """.utf8)
    #expect(BreakHistory(savedData: saved).entries == [
        Entry(start: moment("2026-11-30T09:00:00+01:00"), end: moment("2026-11-30T09:02:00+01:00"),
              outcome: .break(.short, started: .due, ended: .ranFullLength)),
        Entry(start: moment("2026-11-30T11:00:00+01:00"), end: moment("2026-11-30T12:00:00+01:00"),
              outcome: .timeAwayCountedAsLongBreak),
    ])
}

extension BreakHistory.Day {
    /// The breaks that ran, however they ended. A break that comes back after a snooze is one of its own.
    var breaks: Int { ranFullLength + stopped + snoozed + endedByTimeAway }
}
