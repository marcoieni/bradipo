import BradipoCore
import Testing

private extension BreakTimer {
    /// What one change to the timer amounts to, found as the app finds it: from the timer before the change and
    /// after it.
    mutating func event(of change: (inout BreakTimer) -> Void) -> BreakEvent? {
        let old = self
        change(&self)
        return BreakEvent(from: old, to: self)
    }

    /// What one call did to a break by hand, found as the app finds it for a link: from the timer right before the
    /// call and right after it.
    mutating func byHand(of call: (inout BreakTimer) -> Void) -> BreakByHand? {
        let old = self
        call(&self)
        return BreakByHand(from: old, to: self)
    }
}

@Test func aBreakThatComesDueStarts() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(timer.event { $0.tick(at: 19, activity: .active) } == nil)
    #expect(timer.event { $0.tick(at: 20, activity: .active) } == .started(.short))
    // The break goes on, which is no event.
    #expect(timer.event { $0.tick(at: 21, activity: .active) } == nil)
}

@Test func aBreakStartedByHandStarts() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // The timer reports no transition for it, as it plays no sound.
    #expect(timer.event { $0.startBreak(at: 3, activity: .active) } == .started(.short))
}

@Test func aLongBreakTakenWhileAShortOneIsNextStartsAsALongOne() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(timer.breakKind == .short)
    #expect(timer.event { $0.startBreak(.long, at: 3, activity: .active) } == .started(.long))
}

@Test func aBreakThatAMeetingHoldsStartsOnlyOnceTheMeetingIsOver() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(timer.event { $0.tick(at: 20, activity: .meeting) } == nil)
    // The meeting holds a break that's asked for by hand too.
    #expect(timer.event { $0.startBreak(at: 21, activity: .meeting) } == nil)
    #expect(timer.event { $0.tick(at: 22, activity: .active) } == .started(.short))
}

@Test func aStoppedBreakEnds() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    #expect(timer.event { $0.endBreak(at: 22) } == .ended(.short))
}

@Test func aBreakStoppedJustBeforeItRunsOutEndsOnlyOnce() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 20, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 39, activity: .active)
    #expect(timer.event { $0.endBreak(at: 39.95) } == .ended(.short))
    // The tick that would have finished the break finds none running.
    #expect(timer.event { $0.tick(at: 40, activity: .active) } == nil)
}

@Test func aStopThatTheTimerTurnsDownEndsNothing() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 20, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 39, activity: .active)
    // The break has run out by the time of the click, so the timer leaves it for the next tick to finish. The click
    // ends nothing, so the break ends only once.
    #expect(timer.event { $0.endBreak(at: 40) } == nil)
    #expect(timer.event { $0.tick(at: 40, activity: .active) } == .ended(.short))
}

@Test func aSnoozedBreakEndsAndStartsAgainAfterTheSnooze() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0)
    timer.tick(at: 20, activity: .active)
    #expect(timer.event { $0.snoozeBreak(at: 22) } == .ended(.short))
    #expect(timer.event { $0.tick(at: 32, activity: .active) } == .started(.short))
}

@Test func aSnoozeThatTheTimerTurnsDownEndsNothing() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    // The break has run out by the time of the click, so the timer leaves it for the next tick to finish.
    #expect(timer.event { $0.snoozeBreak(at: 25) } == nil)
    #expect(timer.event { $0.tick(at: 25, activity: .active) } == .ended(.short))
}

@Test func aRestartThatTheTimerTurnsDownEndsNothing() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 20, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 39, activity: .active)
    // The break has run out by the time of the click, so the timer leaves it for the next tick to finish rather than
    // starting it over. The break ends then, not a full break later.
    #expect(timer.event { $0.restart(at: 40) } == nil)
    #expect(timer.event { $0.tick(at: 40, activity: .active) } == .ended(.short))
}

@Test func timeAwayEndsABreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    // The timer reports no finish for it, as the break didn't run its full length.
    #expect(timer.event { $0.tick(at: 22, activity: .unavailable) } == .ended(.short))
    // Coming back starts a work interval, not a break.
    #expect(timer.event { $0.tick(at: 100, activity: .active) } == nil)
}

@Test func anEndNamesTheBreakThatEndedRatherThanTheNextOne() {
    // With one short break before each long one, the break after a short one is long, and the other way around.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 60, shortBreaksBeforeLongBreak: 1,
                           now: 0)
    #expect(timer.event { $0.tick(at: 20, activity: .active) } == .started(.short))
    #expect(timer.event { $0.tick(at: 25, activity: .active) } == .ended(.short))
    #expect(timer.breakKind == .long)
    #expect(timer.event { $0.tick(at: 45, activity: .active) } == .started(.long))
    #expect(timer.event { $0.tick(at: 105, activity: .active) } == .ended(.long))
    #expect(timer.breakKind == .short)
}

@Test func aLongBreakEndsAsALongOneAfterLongBreaksAreTurnedOff() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 60, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    // The break keeps running, and from then on the next break is never long.
    #expect(timer.event { $0.configure(workDuration: 20, breakDuration: 5, longBreaksEnabled: false, at: 1) } == nil)
    #expect(timer.event { $0.tick(at: 60, activity: .active) } == .ended(.long))
}

@Test func restartingTheTimerDuringABreakIsNeitherAStartNorAnEnd() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 23, activity: .active)
    #expect(timer.event { $0.restart(at: 23) } == nil)
    // It's the same break at its full length again, which ends as any other does.
    #expect(timer.remainingSeconds == 5)
    #expect(timer.event { $0.tick(at: 28, activity: .active) } == .ended(.short))
}

@Test func addingOrTakingAMinuteDuringABreakIsNeitherAStartNorAnEnd() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 23, activity: .active)
    #expect(timer.event { $0.moveCountdown(by: 60, at: 23) } == nil)
    #expect(timer.event { $0.moveCountdown(by: -60, at: 23) } == nil)
    // It's the same break with as much left as before, which ends as any other does.
    #expect(timer.remainingSeconds == 2)
    #expect(timer.event { $0.tick(at: 25, activity: .active) } == .ended(.short))
}

@Test func aBreakTakenByHandIsStartedByHandAndNoTickReportsItAgain() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(timer.byHand { $0.startBreak(at: 3, activity: .active) } == .started(.short))
    // The app also announces what a tick reports, and a tick while the break runs reports nothing, so a link that
    // takes the break is announced once.
    #expect(timer.tick(at: 4, activity: .active) == nil)
}

@Test func aBreakThatComesDueAsRemindersResumeIsntStartedByHand() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // A call holds the break that's due, and reminders are then paused by hand until after it.
    timer.tick(at: 20, activity: .meeting)
    timer.setManuallyPaused(true, at: 21)
    // Resuming, as a link can, starts no break itself.
    #expect(timer.byHand { $0.setManuallyPaused(false, at: 30) } == nil)
    // The tick after it starts the break that was due. The tick reports that as a break that comes due, and it isn't
    // one started by hand.
    let beforeTick = timer
    #expect(timer.tick(at: 30, activity: .active) == .started)
    #expect(BreakByHand(from: beforeTick, to: timer) == nil)
}

@Test func aStopThatComesOnceTheBreakHasRunOutStopsNothing() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    // The break has run out by the time the link arrives, so the timer turns the stop down.
    #expect(timer.byHand { $0.endBreak(at: 25) } == nil)
    // The tick then finishes the break as having run its full length, which it reports, and that isn't a stop by hand
    // either.
    let beforeTick = timer
    #expect(timer.tick(at: 25, activity: .active) == .finished)
    #expect(BreakByHand(from: beforeTick, to: timer) == nil)
}

@Test func aStopIsStoppedByHandEvenWhenTheNextBreakStartsASecondLater() {
    // A work interval of a second, the shortest that Settings takes.
    var timer = BreakTimer(workDuration: 1, breakDuration: 5, now: 0)
    timer.tick(at: 1, activity: .active)
    let beforeStop = timer
    #expect(timer.byHand { $0.endBreak(at: 2) } == .stopped(.short))
    // A second later, the tick starts the next break. Compared across both calls, a break runs before and after, so
    // the stop shows only around the call that made it.
    #expect(timer.tick(at: 3, activity: .active) == .started)
    #expect(BreakByHand(from: beforeStop, to: timer) == nil)
}

@Test func aSnoozeIsSnoozedByHandAndTheBreakItBringsBackIsnt() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0)
    timer.tick(at: 20, activity: .active)
    #expect(timer.byHand { $0.snoozeBreak(at: 22) } == .snoozed(.short))
    // Once the snooze has gone by, the break comes back on its own.
    #expect(timer.byHand { $0.tick(at: 32, activity: .active) } == nil)
    #expect(timer.phase == .resting)
}

@Test func aBreakSnoozedOutsideWorkingHoursIsSnoozedByHandThoughItWaitsForThem() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // Working hours end during the break, so the snooze has it wait for them rather than come back in 10 seconds.
    timer.tick(at: 2, activity: .active, withinWorkingHours: false)
    #expect(timer.byHand { $0.snoozeBreak(at: 3) } == .snoozed(.short))
    // The timer then waits for working hours rather than counting down a snooze, so it isn't counted as snoozed, but
    // what was done by hand is still a snooze.
    #expect(!timer.isSnoozed)
}

@Test func aPauseDuringABreakEndsItAsASnoozeByHand() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, now: 0)
    timer.tick(at: 20, activity: .active)
    let beforePause = timer
    timer.pause(until: nil, at: 22)
    // The pause snoozes the break first, so the end script and shortcut run, as for any snooze.
    #expect(BreakEvent(from: beforePause, to: timer) == .ended(.short))
    // A link that pauses has VoiceOver say the break is snoozed, as `snooze-break` does.
    #expect(BreakByHand(from: beforePause, to: timer) == .snoozed(.short))
}
