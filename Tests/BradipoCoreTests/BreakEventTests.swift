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
}

@Test func aBreakThatComesDueStarts() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(timer.event { $0.tick(at: 19, activity: .active) } == nil)
    #expect(timer.event { $0.tick(at: 20, activity: .active) } == .started(.short))
    // The break goes on, which is no event.
    #expect(timer.event { $0.tick(at: 21, activity: .active) } == nil)
}

@Test func aBreakThatRunsItsFullLengthEnds() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    #expect(timer.event { $0.tick(at: 25, activity: .active) } == .ended(.short))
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

@Test func aBreakSnoozedBeforeItStartsNeitherStartsNorEnds() {
    var timer = BreakTimer(workDuration: 120, breakDuration: 5, snoozeDuration: 120, now: 0)
    timer.tick(at: 70, activity: .active)
    // No break was running, so none ends, and the end script doesn't run for a break that never started.
    #expect(timer.event { $0.snoozeBreak(at: 70) } == nil)
    #expect(timer.event { $0.tick(at: 120, activity: .active) } == nil)
    // The break starts once, when the snooze is over, which is when the start script runs.
    #expect(timer.event { $0.tick(at: 190, activity: .active) } == .started(.short))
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
