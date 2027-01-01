import BradipoCore
import Foundation
import Testing

@Test func countdownWidthFollowsTheStartingDurationOfEachInterval() {
    var timer = BreakTimer(workDuration: 600, breakDuration: 599, now: 0)
    #expect(timer.formattedRemainingTime == "10:00")
    timer.tick(at: 1, activity: .active)
    #expect(timer.formattedRemainingTime == "09:59")
    timer.startBreak(at: 1, activity: .active)
    #expect(timer.formattedRemainingTime == "9:59")

    // New settings apply to future intervals while the active break keeps its original width.
    timer.configure(workDuration: 300, breakDuration: 600, at: 1)
    timer.tick(at: 595, activity: .active)
    #expect(timer.formattedRemainingTime == "0:05")
    timer.tick(at: 600, activity: .active)
    #expect(timer.formattedRemainingTime == "5:00")
    timer.startBreak(at: 600, activity: .active)
    timer.tick(at: 601, activity: .active)
    #expect(timer.formattedRemainingTime == "09:59")
}

@Test func meetingAtDeadlineDefersOneFullBreakUntilRelease() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 19, activity: .active)
    #expect(timer.tick(at: 20, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    // The call is still on when a break is asked for by hand, so the request's sample finds it and holds the break too.
    timer.startBreak(at: 20, activity: .meeting)
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.remainingSeconds == 0)

    #expect(timer.tick(at: 3620, activity: .meeting) == nil)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 0)

    #expect(timer.tick(at: 3620.25, activity: .active) == .started)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 5)
    #expect(timer.tick(at: 3625.25, activity: .active) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
}

@Test func dictationCountsTowardTheOriginalWorkDeadline() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 3.75, activity: .active)
    timer.tick(at: 4, activity: .meeting)
    #expect(!timer.canStartBreak)
    // Dictation is still on when a break is asked for by hand, so the break doesn't start.
    timer.startBreak(at: 4, activity: .meeting)
    timer.tick(at: 9, activity: .meeting)
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 11)

    timer.tick(at: 11.125, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 9)
    #expect(timer.timeUntilNextDisplayedSecond == 0.875)
    timer.tick(at: 20, activity: .active)
    #expect(timer.phase == .resting)
}

@Test func manualPauseHoldsAnOverdueBreakAndSleepClearsIt() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 25, activity: .meeting)
    timer.setManuallyPaused(true, at: 25)
    timer.tick(at: 30, activity: .active)
    #expect(timer.pauseReason == .manual)
    #expect(timer.remainingSeconds == 0)

    timer.setManuallyPaused(false, at: 35)
    timer.tick(at: 35, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    timer.tick(at: 36, activity: .unavailable)
    timer.tick(at: 100, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
}

@Test func elapsedTimeAndThePauseActionDuringARest() {
    var timer = BreakTimer(workDuration: 120, breakDuration: 90, now: 100)
    timer.tick(at: 111.6, activity: .active)
    #expect(timer.remainingSeconds == 109)
    timer.startBreak(at: 112, activity: .active)

    // The timer ignores a pause during a break, so the rest still ends on schedule.
    timer.setManuallyPaused(true, at: 173)
    timer.tick(at: 201, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 1)
    timer.tick(at: 202, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 120)
}

@Test(arguments: [ActivityState.active, .meeting])
func meetingDuringBreakPreservesItsDeadline(activityAtEnd: ActivityState) {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.tick(at: 60, activity: .active)
    timer.tick(at: 68, activity: .meeting)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 12)

    // A short dictation can end during the break, while a call can outlast it.
    timer.tick(at: 79, activity: activityAtEnd)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 1)
    #expect(timer.tick(at: 80, activity: activityAtEnd) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
    timer.tick(at: 81, activity: activityAtEnd)
    #expect(timer.remainingSeconds == 59)
}

@Test func anAppInFrontAtTheDeadlineHoldsOneFullBreakUntilAnotherAppIsInFront() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // The countdown runs on while the game is in front, as it does during a call.
    timer.tick(at: 19, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 1)
    #expect(timer.tick(at: 20, activity: .appInFront("Factorio")) == nil)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    #expect(timer.remainingSeconds == 0)

    // An hour of play later, the break is still due.
    #expect(timer.tick(at: 3620, activity: .appInFront("Factorio")) == nil)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 0)

    // It starts at its full length once another app is in front.
    #expect(timer.tick(at: 3620.25, activity: .active) == .started)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 5)
    #expect(timer.tick(at: 3625.25, activity: .active) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
}

@Test func fullScreenHoldsOneBreakAtZeroAndUsesTheAppGracePeriod() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 2, appGracePeriod: 4, now: 0)
    let fullScreen = ActivityState.fullScreen("Safari")
    timer.startBreak(at: 10, activity: fullScreen)
    #expect(!timer.canStartBreak)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 20, activity: fullScreen) == nil)
    #expect(timer.pauseReason == .appInFront("Safari"))
    #expect(timer.remainingSeconds == 0)
    #expect(timer.isBreakDue(at: 21))
    #expect(timer.tick(at: 21, activity: .active) == nil)
    #expect(timer.remainingSeconds == 4)
    // Going back into full screen during the grace period holds the same break again.
    #expect(timer.tick(at: 23, activity: fullScreen) == nil)
    #expect(timer.remainingSeconds == 0)
    #expect(timer.tick(at: 24, activity: .active) == nil)
    #expect(timer.tick(at: 28, activity: .active) == .started)
    #expect(timer.remainingSeconds == 5)
    #expect(timer.tick(at: 33, activity: fullScreen) == .finished)
}

@Test func aFullScreenWindowSeenBeforeTheDeadlineDoesntImplyAHoldAtTheDeadline() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 4, now: 0)
    // The menu saw full screen at 10 seconds. Leaving it doesn't trigger a tick, so a late tick can't assume
    // the window was still in full screen when the break came due.
    timer.tick(at: 10, activity: .fullScreen("Safari"))
    #expect(timer.tick(at: 20.25, activity: .active) == .started)
}

@Test func anAppInFrontKeepsABreakTakenByHandFromStarting() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 4, activity: .appInFront("Factorio"))
    // The menu greys out its break actions by this.
    #expect(!timer.canStartBreak)
    // A link can still ask for a break, and the request's sample finds the game in front.
    timer.startBreak(at: 5, activity: .appInFront("Factorio"))
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 15)

    // Asking for a break that the game holds doesn't release it either.
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    timer.startBreak(at: 21, activity: .appInFront("Factorio"))
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == .appInFront("Factorio"))
}

@Test func aBreakRunningWhenAnAppThatHoldsBreaksComesToTheFrontFinishesOnSchedule() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.tick(at: 60, activity: .active)
    // Switching to the game 8 seconds into the break neither ends the break nor stops its countdown.
    timer.tick(at: 68, activity: .appInFront("Factorio"))
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 12)
    #expect(timer.tick(at: 80, activity: .appInFront("Factorio")) == .finished)
    // The next work interval counts down with the game still in front.
    #expect(timer.phase == .working)
    timer.tick(at: 81, activity: .appInFront("Factorio"))
    #expect(timer.remainingSeconds == 59)
}

@Test func aBreakThatAnAppInFrontHoldsStaysDueAndWaitsForTheAppToLeaveTheFront() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // The tick after the game leaves the front could start the break, so the app reads the camera and microphone for
    // it, which can find a call that holds the break in the game's place.
    #expect(timer.isBreakDue(at: 20.25))
    // Another app coming to the front ticks, and so does the game quitting, even when macOS doesn't report it (see
    // `timeUntilNextTick`), so the app doesn't recheck in between.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)
}

@Test func aBreakThatAnAppInFrontHeldGoesOnWaitingForAnotherAppThatHoldsBreaks() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // Switching straight from one game to another doesn't start the break. The second game holds it now, so the menu
    // names that one.
    #expect(timer.tick(at: 30, activity: .appInFront("Chess")) == nil)
    #expect(timer.pauseReason == .appInFront("Chess"))
    #expect(timer.remainingSeconds == 0)
    // Leaving both starts the break at its full length.
    #expect(timer.tick(at: 40, activity: .active) == .started)
    #expect(timer.remainingSeconds == 5)
    // It was one break that the two games held in turn, so work follows it rather than a second break.
    #expect(timer.tick(at: 45, activity: .active) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
}

@Test func aBreakThatAnAppInFrontHeldGoesOnWaitingForAMeeting() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    // Leaving the game for a call doesn't start the break. It waits for the call instead.
    #expect(timer.tick(at: 30, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    // Back in the game with the call still on, the game holds it again.
    #expect(timer.tick(at: 40, activity: .appInFront("Factorio")) == nil)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // Only a tick that finds neither starts it.
    #expect(timer.tick(at: 50, activity: .active) == .started)
    #expect(timer.remainingSeconds == 5)
}

@Test func aGracePeriodWaitsOnceACallStopsHoldingTheBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, appGracePeriod: 15, now: 0)
    // The work interval runs out during a call, which holds the break at zero.
    timer.tick(at: 20, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.remainingSeconds == 0)

    // The call ends an hour later. Rather than start then, the break waits out the grace period after a meeting, not
    // the one after an app, and the countdown runs it down as it runs down the end of a work interval.
    #expect(timer.tick(at: 3620, activity: .active) == nil)
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 3629, activity: .active) == nil)
    #expect(timer.remainingSeconds == 1)

    // It starts at its full length once the grace period has gone by.
    #expect(timer.tick(at: 3630, activity: .active) == .started)
    #expect(timer.remainingSeconds == 5)
}

@Test func aGracePeriodWaitsOnceAnAppInFrontStopsHoldingTheBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // Another app comes to the front, and the break waits out the grace period after an app from then, not the one
    // after a meeting.
    #expect(timer.tick(at: 60, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 70, activity: .active) == .started)
}

@Test func anAppInFrontLeftJustAfterTheDeadlineHeldTheBreakUntilThen() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appInFront("Factorio"))
    // The tick for the deadline can fire up to 0.1 s late, and leaving the app ticks at once, so the tick for leaving
    // it just after the deadline comes first. The app was in front at the deadline, so it held the break, which waits
    // out the grace period after an app from this tick, as it would if a tick at the deadline had found the app in
    // front.
    #expect(timer.tick(at: 20.05, activity: .active) == nil)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 30.05, activity: .active) == .started)
}

@Test func anOpenAppHoldsABreakThatsDueUntilItQuits() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 19, activity: .appOpen("Factorio"))
    // The countdown runs on while the app is open.
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 1)
    #expect(timer.tick(at: 20, activity: .appOpen("Factorio")) == nil)
    #expect(timer.pauseReason == .appOpen("Factorio"))
    // Coming to the front and leaving it again changes what the hold is called, not the hold.
    #expect(timer.tick(at: 30, activity: .appInFront("Factorio")) == nil)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    #expect(timer.tick(at: 3600, activity: .appOpen("Factorio")) == nil)
    #expect(timer.remainingSeconds == 0)
    // The app quits, and the break waits out the grace period after an app, not the one after a meeting.
    #expect(timer.tick(at: 3620, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 3630, activity: .active) == .started)
    #expect(timer.remainingSeconds == 5)
}

@Test func anOpenAppLetsABreakStartByHand() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 9, now: 0)
    timer.tick(at: 4, activity: .appOpen("Factorio"))
    #expect(timer.canStartBreak)
    timer.startBreak(at: 5, activity: .appOpen("Factorio"))
    #expect(timer.phase == .resting)
    // The app doesn't end a break that's running, which finishes on schedule.
    #expect(timer.tick(at: 10, activity: .appOpen("Factorio")) == .finished)
    // Nor does it keep one that it holds from starting by hand, of either kind.
    timer.tick(at: 30, activity: .appOpen("Factorio"))
    #expect(timer.pauseReason == .appOpen("Factorio"))
    #expect(timer.canStartBreak)
    timer.startBreak(.long, at: 40, activity: .appOpen("Factorio"))
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
}

@Test func aBreakTakenByHandRightAtTheDeadlineStartsWhileAnAppIsOpen() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 9, now: 0)
    timer.tick(at: 19, activity: .appOpen("Factorio"))
    timer.startBreak(.long, at: 20, activity: .appOpen("Factorio"))
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
}

@Test func aCallKeepsABreakFromStartingByHandWhileAnAppIsOpen() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 4, activity: .appOpen("Factorio"))
    // The sample for the break finds a call, which it reports before an app that's only open.
    timer.startBreak(at: 5, activity: .meeting)
    #expect(timer.phase == .working)
    #expect(!timer.canStartBreak)
}

@Test func anAppThatOpensDuringTheGracePeriodHoldsTheBreakAgain() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .meeting)
    #expect(timer.tick(at: 30, activity: .active) == nil)
    #expect(timer.remainingSeconds == 15)
    #expect(timer.tick(at: 35, activity: .appOpen("Factorio")) == nil)
    #expect(timer.pauseReason == .appOpen("Factorio"))
    #expect(timer.remainingSeconds == 0)
    // The app held the break last, so its own grace period follows, in full.
    #expect(timer.tick(at: 50, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 60, activity: .active) == .started)
}

@Test func anOpenAppGoesOnHoldingABreakOnceACallEnds() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.tick(at: 30, activity: .appOpen("Factorio")) == nil)
    #expect(timer.pauseReason == .appOpen("Factorio"))
    #expect(timer.tick(at: 40, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
}

@Test func anOpenAppThatQuitsJustAfterTheDeadlineHeldTheBreakUntilThen() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appOpen("Factorio"))
    // Quitting ticks at once, which can come before the late tick for the deadline, as leaving an app in front can.
    #expect(timer.tick(at: 20.05, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 30.05, activity: .active) == .started)
}

@Test func aPauseByHandJustAfterTheDeadlineKeepsTheHoldOfAnAppInFront() {
    // A break that nothing is known to have held waits out the longer grace period, here the one after a meeting, so
    // waiting out the shorter one after an app shows that the pause kept the app's hold.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appInFront("Factorio"))
    // Paused just after the deadline, before its late tick, the countdown stops at zero with the app still in front.
    timer.setManuallyPaused(true, at: 20.05)
    // The app leaves the front while reminders are paused.
    timer.tick(at: 22, activity: .active)
    // Resumed, the break waits out the grace period after an app, as it would if the tick for the deadline had found
    // the app.
    timer.setManuallyPaused(false, at: 23)
    #expect(timer.tick(at: 23, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 32, activity: .active) == nil)
    #expect(timer.tick(at: 33, activity: .active) == .started)
}

@Test func anAppStillInFrontWhenTheTickForTheDeadlineComesLateHoldsTheBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appInFront("Factorio"))
    // The app hasn't left the front, so it holds the break at zero, and no grace period starts until it leaves.
    #expect(timer.tick(at: 20.05, activity: .appInFront("Factorio")) == nil)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    #expect(timer.remainingSeconds == 0)
}

@Test func anAppInFrontLeftRightAtTheDeadlineDoesntHoldTheBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appInFront("Factorio"))
    // A tick right at the deadline decides by its own sample, and the app has left the front by then, so the break
    // starts with no grace period.
    #expect(timer.tick(at: 20, activity: .active) == .started)
}

@Test func anAppInFrontLeftJustBeforeTheDeadlineDoesntHoldTheBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appInFront("Factorio"))
    // Left just before the deadline, the app never held the break, so the break starts as it comes due, with no grace
    // period.
    #expect(timer.tick(at: 19.95, activity: .active) == nil)
    #expect(timer.tick(at: 20, activity: .active) == .started)
}

@Test func aCallFoundBeforeTheDeadlineDoesntHoldABreakWhoseTickComesLate() {
    // Both grace periods are on, so the break starting shows that the late tick took no hold from the call. With the
    // grace period after an app off, a late tick that wrongly took the call for an app's hold would start it all the
    // same.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, appGracePeriod: 10, now: 0)
    // A break asked for by hand reads the camera and microphone, and the call they find turns it down.
    timer.startBreak(at: 5, activity: .meeting)
    #expect(timer.phase == .working)
    // With the countdown hidden, the next tick is the one for the deadline, which comes a little late. Unlike leaving
    // an app in front, the end of a call doesn't tick, so the call may have ended long before the deadline, and the
    // break starts with no grace period.
    #expect(timer.tick(at: 20.05, activity: .active) == .started)
}

/// A timer with 20-second work intervals and 5-second breaks, whose break a call held when it came due at 20 s. The
/// call ended at 30 s, so the 10-second grace period after it runs until 40 s, when the break starts.
private func gracePeriodAfterACall() -> BreakTimer {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .meeting)
    timer.tick(at: 30, activity: .active)
    return timer
}

@Test func aCallDuringTheGracePeriodHoldsTheBreakAgainAndTheGracePeriodStartsOverAfterIt() {
    var timer = gracePeriodAfterACall()
    // The call ended at 30 s, so all 10 seconds of the grace period are left.
    #expect(timer.remainingSeconds == 10)

    // 4 seconds in, the call picks up again, as when someone rejoins it. The break was due already, so the call holds
    // it at zero at once, rather than once the grace period runs out.
    #expect(timer.tick(at: 34, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.remainingSeconds == 0)

    // Once the call ends, the whole grace period starts over, rather than the 6 seconds that were left of it.
    #expect(timer.tick(at: 40, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 49, activity: .active) == nil)
    #expect(timer.tick(at: 50, activity: .active) == .started)
}

@Test func anotherAppThatHoldsBreaksComingToTheFrontDuringTheGracePeriodHoldsTheBreakAgain() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    timer.tick(at: 30, activity: .active)
    // 3 seconds into the grace period, another game comes to the front, and the menu names that one.
    #expect(timer.tick(at: 33, activity: .appInFront("Chess")) == nil)
    #expect(timer.pauseReason == .appInFront("Chess"))
    #expect(timer.remainingSeconds == 0)
    // Leaving it starts the grace period over.
    timer.tick(at: 45, activity: .active)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 55, activity: .active) == .started)
}

@Test func anAppThatHoldsTheBreakDuringTheGracePeriodAfterAMeetingIsFollowedByItsOwn() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, appGracePeriod: 15, now: 0)
    timer.tick(at: 20, activity: .meeting)
    timer.tick(at: 30, activity: .active)
    #expect(timer.remainingSeconds == 10)
    // 4 seconds into the grace period after the call, a game comes to the front, which holds the break again at once.
    #expect(timer.tick(at: 34, activity: .appInFront("Factorio")) == nil)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // The game held the break last, so once it leaves the front, the grace period after an app starts.
    #expect(timer.tick(at: 40, activity: .active) == nil)
    #expect(timer.remainingSeconds == 15)
    #expect(timer.tick(at: 54, activity: .active) == nil)
    #expect(timer.tick(at: 55, activity: .active) == .started)
}

@Test(arguments: [ActivityState.appInFront("Factorio"), .fullScreen("Factorio")])
func aCallThatOutlastsAnAppHoldIsFollowedByTheGracePeriodAfterAMeeting(holding: ActivityState) {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, appGracePeriod: 15, now: 0)
    // A game is in front during a call as the break comes due. A sample that finds both reports the app, so it's the
    // game that holds the break.
    timer.tick(at: 20, activity: holding)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // The game leaves the front or exits full screen while the call goes on, so no grace period starts yet.
    #expect(timer.tick(at: 30, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.remainingSeconds == 0)
    // The call held the break last, so once it ends, the break waits out the grace period after a meeting.
    #expect(timer.tick(at: 40, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 50, activity: .active) == .started)
}

@Test func aBreakThatACallHeldStartsAtOnceWhileOnlyAppsHaveAGracePeriod() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 10, now: 0)
    // The grace period after a meeting is off, so the break that a call held starts as the call ends.
    timer.tick(at: 20, activity: .meeting)
    #expect(timer.tick(at: 30, activity: .active) == .started)
    #expect(timer.tick(at: 35, activity: .active) == .finished)
    // The next break comes due while a game is in front, and once the game leaves the front, it waits out the grace
    // period after an app.
    timer.tick(at: 55, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == .appInFront("Factorio"))
    #expect(timer.tick(at: 60, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 70, activity: .active) == .started)
}

@Test func aPauseByHandPastTheDeadlineIsFollowedByTheLongerGracePeriod() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    // A game in front held the last break, which waited out the grace period after an app.
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    timer.tick(at: 25, activity: .active)
    #expect(timer.tick(at: 35, activity: .active) == .started)
    #expect(timer.tick(at: 40, activity: .active) == .finished)
    // Paused just after the next deadline, before the tick for it, the countdown stops at zero with nothing holding
    // the break.
    timer.setManuallyPaused(true, at: 60.05)
    #expect(timer.remainingSeconds == 0)
    // Resumed, the break waits out a grace period, as one held at zero does. Nothing is known to have held it, so it's
    // the longer one, the grace period after a meeting, rather than the one after the game that held the last break.
    timer.setManuallyPaused(false, at: 63)
    #expect(timer.tick(at: 63, activity: .active) == nil)
    #expect(timer.remainingSeconds == 15)
}

@Test func aPauseByHandPastTheDeadlineIsFollowedByTheGracePeriodAfterAnAppWhenThatsTheLonger() {
    // The grace period after a meeting is off, so the longer one is the one after an app.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 0, appGracePeriod: 10, now: 0)
    // Paused just after the deadline, before the tick for it, the countdown stops at zero with nothing holding the
    // break.
    timer.setManuallyPaused(true, at: 20.05)
    #expect(timer.remainingSeconds == 0)
    // Resumed, the break waits out the grace period after an app, rather than starting at once as it would after a
    // meeting.
    timer.setManuallyPaused(false, at: 23)
    #expect(timer.tick(at: 23, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
}

@Test func aPauseByHandJustAfterTheGracePeriodRunsOutKeepsTheHoldOfAnAppInFront() {
    // A break that nothing is known to have held waits out the longer grace period, here the one after a meeting, so
    // waiting out the shorter one after an app shows that the pause kept the app's hold.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    timer.tick(at: 30, activity: .active)
    #expect(timer.remainingSeconds == 10)
    // Paused just after the grace period runs out, before the tick for its end, the countdown stops at zero.
    timer.setManuallyPaused(true, at: 40.05)
    #expect(timer.remainingSeconds == 0)
    // Resumed, the break waits out the grace period after an app again, as the app held it last.
    timer.setManuallyPaused(false, at: 45)
    #expect(timer.tick(at: 45, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 54, activity: .active) == nil)
    #expect(timer.tick(at: 55, activity: .active) == .started)
}

@Test func aPauseByHandJustAfterTheGracePeriodThatALateTickStartedKeepsTheHoldOfAnAppInFront() {
    // A break that nothing is known to have held waits out the longer grace period, here the one after a meeting, so
    // waiting out the shorter one after an app shows that the late tick's hold survived the pause.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 15, appGracePeriod: 10, now: 0)
    timer.tick(at: 5, activity: .appInFront("Factorio"))
    // The tick for leaving the app comes just after the deadline, so no tick found the app holding the break, but it
    // held it until then, and the grace period after an app starts.
    timer.tick(at: 20.05, activity: .active)
    #expect(timer.remainingSeconds == 10)
    // Paused just after that grace period runs out, before the tick for its end, the countdown stops at zero.
    timer.setManuallyPaused(true, at: 30.1)
    #expect(timer.remainingSeconds == 0)
    // Resumed, the break waits out the grace period after an app again, as the app held it last.
    timer.setManuallyPaused(false, at: 35)
    #expect(timer.tick(at: 35, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 44, activity: .active) == nil)
    #expect(timer.tick(at: 45, activity: .active) == .started)
}

@Test func aBreakTakenByHandDoesntWaitOutTheGracePeriod() {
    // Asked for 3 seconds into the grace period, the break starts at once, with all of its 5 seconds.
    var waiting = gracePeriodAfterACall()
    waiting.startBreak(at: 33, activity: .active)
    #expect(waiting.phase == .resting)
    #expect(waiting.remainingSeconds == 5)

    // Asked for while the call holds the break, the request's own sample finds the call over. On a tick, that would
    // start the grace period, but someone asked for the break, so it starts at once too, of the kind asked for.
    var held = BreakTimer(workDuration: 20, breakDuration: 5, longBreakDuration: 60, meetingGracePeriod: 10, now: 0)
    held.tick(at: 20, activity: .meeting)
    held.startBreak(.long, at: 30, activity: .active)
    #expect(held.phase == .resting)
    #expect(held.breakKind == .long)
}

@Test func timeAwayDuringTheGracePeriodStartsAFreshWorkInterval() {
    var timer = gracePeriodAfterACall()
    // The screen locks 4 seconds into the grace period, which drops the break that was due, as it drops one that a
    // call holds.
    timer.tick(at: 34, activity: .unavailable)
    // Back at 100 s, a fresh work interval starts with all of its 20 seconds.
    #expect(timer.tick(at: 100, activity: .active) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 20)
    // The break that was due is gone, so a call that starts in the middle of the fresh work interval doesn't hold the
    // countdown, as it would hold a break that waits out its grace period.
    #expect(timer.tick(at: 110, activity: .meeting) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 10)
    // Nothing held the next break, so it starts as it comes due, without a grace period.
    #expect(timer.tick(at: 120, activity: .active) == .started)
}

@Test func theEndOfWorkingHoursDuringTheGracePeriodDropsTheBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, appGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .appInFront("Factorio"))
    timer.tick(at: 30, activity: .active)
    // The hours end 4 seconds into the grace period, and the countdown waits at its full length, as it does when they
    // end while an app in front holds the break.
    timer.tick(at: 34, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.remainingSeconds == 20)
    // A fresh work interval runs once they begin.
    timer.tick(at: 100, activity: .active)
    #expect(timer.remainingSeconds == 20)
    // The break that was due is gone, so a call that starts in the middle of the fresh work interval doesn't hold the
    // countdown, as it would hold a break that waits out its grace period.
    #expect(timer.tick(at: 110, activity: .meeting) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 10)
    // Nothing held its break, which starts as it comes due, without a grace period.
    #expect(timer.tick(at: 120, activity: .active) == .started)
}

@Test func aPauseByHandDuringTheGracePeriodHoldsWhatsLeftOfIt() {
    var timer = gracePeriodAfterACall()
    // Paused 4 seconds in, the countdown stops at the 6 seconds left, as it does during a work interval.
    timer.setManuallyPaused(true, at: 34)
    #expect(timer.remainingSeconds == 6)
    timer.tick(at: 600, activity: .active)
    #expect(timer.pauseReason == .manual)
    #expect(timer.remainingSeconds == 6)

    // Resumed, the grace period runs on from there, so a call that starts before it ends still holds the break again
    // at once.
    timer.setManuallyPaused(false, at: 900)
    timer.tick(at: 902, activity: .active)
    #expect(timer.remainingSeconds == 4)
    #expect(timer.tick(at: 903, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.remainingSeconds == 0)
}

@Test func aGracePeriodThatsRunningKeepsItsLengthWhenItsTurnedOff() {
    var timer = gracePeriodAfterACall()
    // Like a snooze, a grace period that's running keeps its length, so the break still starts as it runs out, at
    // 40 s, 10 seconds after the call ended.
    timer.configure(workDuration: 20, breakDuration: 5, meetingGracePeriod: 0, at: 32)
    #expect(timer.tick(at: 35, activity: .active) == nil)
    #expect(timer.remainingSeconds == 5)
    #expect(timer.tick(at: 40, activity: .active) == .started)

    // The next break that a call holds starts as soon as the call ends.
    #expect(timer.tick(at: 45, activity: .active) == .finished)
    timer.tick(at: 65, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.tick(at: 70, activity: .active) == .started)
}

@Test func aGracePeriodTurnedOnWhileACallHoldsTheBreakAppliesOnceTheCallEnds() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .meeting)
    // Settings turns the grace period on, at 7 seconds, while the call holds the break.
    timer.configure(workDuration: 20, breakDuration: 5, meetingGracePeriod: 7, at: 25)
    #expect(timer.tick(at: 30, activity: .active) == nil)
    // The call ended at 30, so the break still waits a second before 37, and starts then.
    #expect(timer.tick(at: 36, activity: .active) == nil)
    #expect(timer.remainingSeconds == 1)
    #expect(timer.tick(at: 37, activity: .active) == .started)
}

@Test func aGracePeriodLastsNoLongerThanTheWorkInterval() {
    var timer = BreakTimer(workDuration: 5 * 60, breakDuration: 20, meetingGracePeriod: 15 * 60, now: 0)
    timer.tick(at: 5 * 60, activity: .meeting)
    // As with a snooze, the countdown in the menu bar keeps the width of the work interval's. Running down 15
    // minutes, it would read 15:00, a digit wider than the 5:00 it reads as each work interval starts.
    timer.tick(at: 6 * 60, activity: .active)
    #expect(timer.formattedRemainingTime == "5:00")
    #expect(timer.tick(at: 11 * 60, activity: .active) == .started)
}

@Test func lengtheningTheWorkIntervalBringsBackTheGracePeriodSet() {
    var timer = BreakTimer(workDuration: 30, breakDuration: 20, meetingGracePeriod: 60, now: 0)
    timer.tick(at: 30, activity: .meeting)
    timer.tick(at: 31, activity: .active)
    // A 30-second work interval holds the grace period to 30 seconds, but the minute set stays set.
    #expect(timer.remainingSeconds == 30)
    #expect(timer.meetingGracePeriod == 60)
    // So a long enough work interval lets the grace period last it all again, without setting it anew.
    timer.configure(workDuration: 20 * 60, breakDuration: 20, at: 32)
    timer.tick(at: 32 + 20 * 60, activity: .meeting)
    timer.tick(at: 33 + 20 * 60, activity: .active)
    #expect(timer.remainingSeconds == 60)
}

@Test func aMinuteAddedToTheGracePeriodMakesItAnOrdinaryCountdown() {
    var timer = gracePeriodAfterACall()
    // With 8 seconds left, a minute is added, as it can be to a countdown that a call holds at zero.
    timer.moveCountdown(by: 60, at: 32)
    #expect(timer.remainingSeconds == 68)
    // So the break is no longer due. The countdown runs on through a call that starts now, as it does before any
    // break comes due, and the call holds the break only once the countdown runs out.
    #expect(timer.tick(at: 40, activity: .meeting) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 60)
    timer.tick(at: 100, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
}

@Test func aMinuteAddedWhileACallHoldsTheBreakRunsInFull() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .meeting)
    timer.moveCountdown(by: 60, at: 25)
    // The break is no longer due, so the call that's still on doesn't hold the countdown, which runs the minute down
    // in full rather than as the grace period after a hold.
    #expect(timer.tick(at: 30, activity: .meeting) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 55)
    // Once the minute runs out, the call holds the break again, and once the call ends, the grace period applies.
    timer.tick(at: 85, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.tick(at: 90, activity: .active) == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 100, activity: .active) == .started)
}

@Test func restartingTheTimerDuringTheGracePeriodStartsAFreshWorkInterval() {
    var timer = gracePeriodAfterACall()
    timer.restart(at: 33)
    // The fresh work interval has all of its 20 seconds.
    #expect(timer.remainingSeconds == 20)
    // The break that was due is gone, so a call that starts now doesn't hold the fresh countdown.
    #expect(timer.tick(at: 40, activity: .meeting) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 13)
    // Nothing held its break, which starts as it comes due, without a grace period.
    #expect(timer.tick(at: 53, activity: .active) == .started)
}

@Test func aSnoozeOfABreakThatWaitedOutTheGracePeriodRunsLikeAnyOther() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, snoozeDuration: 10, meetingGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .meeting)
    timer.tick(at: 30, activity: .active)
    #expect(timer.tick(at: 40, activity: .active) == .started)
    timer.snoozeBreak(at: 42)
    // The break that waited out the grace period has started, so the snooze is a countdown like any other: a call
    // that starts in the middle of it doesn't hold the break, as it would hold one that waits out its grace period.
    #expect(timer.tick(at: 47, activity: .meeting) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 5)
    // The call holds the break only once the snooze runs out.
    timer.tick(at: 52, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
}

@Test func clearsExistingBreakWhenMacBecomesUnavailable() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 10, now: 100)
    timer.startBreak(at: 100, activity: .active)
    timer.tick(at: 104, activity: .unavailable)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
    timer.tick(at: 108, activity: .active)
    #expect(timer.remainingSeconds == 20)
}

@Test(arguments: [false, true])
func unavailableMacWaitsForWakeBeforeSchedulingMoreTicks(manuallyPaused: Bool) {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 7, activity: .active)
    timer.setManuallyPaused(manuallyPaused, at: 7)
    timer.tick(at: 8, activity: .unavailable)
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)

    // Wake is the first sample after a long absence, even if manual pause
    // took precedence over the away message in the menu.
    timer.tick(at: 3608, activity: .active)
    #expect(timer.remainingSeconds == 20)
    // Only the countdown needs a timer. Resuming from the menu ticks on its own.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == (manuallyPaused ? nil : 1))
    timer.tick(at: 3609, activity: .active)
    #expect(timer.remainingSeconds == (manuallyPaused ? 20 : 19))
}

@Test func resumeRespectsEnvironmentAndSleepResetsWork() {
    var timer = BreakTimer(workDuration: 100, breakDuration: 20, now: 0)
    timer.tick(at: 95, activity: .active)
    timer.setManuallyPaused(true, at: 95)
    timer.tick(at: 110, activity: .meeting)
    timer.setManuallyPaused(false, at: 111)
    #expect(!timer.canStartBreak)
    #expect(timer.remainingSeconds == 5)

    timer.tick(at: 150, activity: .unavailable)
    timer.tick(at: 4600, activity: .active)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 100)
}

@Test func changesToDurationApplyToTheNextRest() {
    var timer = BreakTimer(workDuration: 120, breakDuration: 20, now: 0)
    timer.startBreak(at: 2, activity: .active)
    timer.configure(workDuration: 60, breakDuration: 5, at: 7)
    timer.tick(at: 12, activity: .active)
    #expect(timer.remainingSeconds == 10)
    timer.tick(at: 22, activity: .active)
    #expect(timer.remainingSeconds == 60)
    timer.tick(at: 82, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 5)
}

@Test func restartingDuringABreakRestoresItsFullDuration() {
    var timer = BreakTimer(workDuration: 120, breakDuration: 20, now: 0)
    timer.startBreak(at: 65, activity: .active)
    timer.tick(at: 72, activity: .active)
    // A length change is for the next break. This break still lasts 20 seconds.
    timer.configure(workDuration: 120, breakDuration: 30, at: 72)
    timer.restart(at: 73)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 20)

    timer.tick(at: 85, activity: .active)
    #expect(timer.remainingSeconds == 8)
    timer.tick(at: 93, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 120)
}

@Test func stoppingABreakStartsAFreshWorkInterval() {
    var timer = BreakTimer(workDuration: 120, breakDuration: 20, now: 0)
    timer.startBreak(at: 65, activity: .active)
    timer.endBreak(at: 73)

    // The original break deadline must not end the new work interval.
    timer.tick(at: 85, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 108)
}

@Test func aStopThatComesOnceTheNextWorkIntervalHasStartedChangesNothing() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .active)
    #expect(timer.tick(at: 25, activity: .active) == .finished)
    timer.tick(at: 30, activity: .active)
    // A stop between breaks, such as from Stop Short Break chosen in the menu just as the break ran out: AppKit sends
    // the item's action only once the menu has faded out, by when the next work interval can have started.
    timer.endBreak(at: 30)
    // The work interval goes on rather than starting over.
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 15)
}

/// A 2-minute strict break that came due at 0, after a 1-minute work interval.
private func strictBreak() -> BreakTimer {
    var timer = BreakTimer(workDuration: 60, breakDuration: 120, snoozeDuration: 20, now: -60)
    timer.strictBreaks = true
    timer.tick(at: 0, activity: .active)
    return timer
}

@Test func aStrictBreakCannotBeStoppedSnoozedPausedOrMadeShorter() {
    var timer = strictBreak()
    #expect(timer.phase == .resting)
    #expect(!timer.canStopBreak)
    #expect(!timer.canSnooze)
    #expect(!timer.hasSnoozeChoice)
    #expect(!timer.canMoveCountdown(by: -60))

    timer.endBreak(at: 10)
    timer.snoozeBreak(at: 10)
    timer.snoozeBreak(for: 60, at: 10)
    timer.pause(until: nil, at: 10)
    let moved = timer.moveCountdown(by: -60, at: 10)
    #expect(!moved)

    // The break goes on as if none of them had been asked for, and runs its full length.
    timer.tick(at: 10, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 110)
    #expect(!timer.isManuallyPaused)
    #expect(timer.tick(at: 120, activity: .active) == .finished)
    #expect(!timer.isSnoozed)
}

@Test func aStrictBreakCanStillBeMadeLongerAndStartOver() {
    var timer = strictBreak()
    #expect(timer.canMoveCountdown(by: 60))
    timer.moveCountdown(by: 60, at: 10)
    #expect(timer.remainingSeconds == 170)
    timer.restart(at: 20)
    #expect(timer.remainingSeconds == 180)
}

@Test func timeAddedToAStrictBreakCanBeTakenBackButNoMore() {
    var timer = strictBreak()
    timer.moveCountdown(by: 60, at: 10)
    timer.moveCountdown(by: 120, at: 10)
    #expect(timer.remainingSeconds == 290)
    // More than was added is turned down whole rather than in part.
    #expect(!timer.canMoveCountdown(by: -240))
    let movedTooFar = timer.moveCountdown(by: -240, at: 10)
    #expect(!movedTooFar)
    #expect(timer.remainingSeconds == 290)

    for left in [230, 170, 110] {
        #expect(timer.canMoveCountdown(by: -60))
        timer.moveCountdown(by: -60, at: 10)
        #expect(timer.remainingSeconds == left)
    }
    // It's as long as it started, so not even a second can go.
    #expect(!timer.canMoveCountdown(by: -60))
    #expect(!timer.canMoveCountdown(by: -1))
    // Time can be added and taken back again.
    timer.moveCountdown(by: 60, at: 10)
    timer.moveCountdown(by: -60, at: 10)
    #expect(!timer.canMoveCountdown(by: -1))
    #expect(timer.tick(at: 119, activity: .active) == nil)
    #expect(timer.tick(at: 120, activity: .active) == .finished)
}

@Test func takingBackTimeNeverEndsAStrictBreak() {
    var timer = strictBreak()
    timer.moveCountdown(by: 60, at: 0)
    // With 50 seconds to go, the break has already run into the minute that was added.
    timer.tick(at: 130, activity: .active)
    #expect(!timer.canMoveCountdown(by: -60))
    let moved = timer.moveCountdown(by: -60, at: 130)
    #expect(!moved)
    #expect(timer.phase == .resting)
}

@Test func startingAStrictBreakOverLeavesItsShortestLength() {
    var timer = strictBreak()
    timer.moveCountdown(by: 60, at: 10)
    // It starts over with the minute that was added, which can still be taken back, but nothing else.
    timer.restart(at: 100)
    #expect(timer.remainingSeconds == 180)
    timer.moveCountdown(by: -60, at: 100)
    #expect(timer.remainingSeconds == 120)
    #expect(!timer.canMoveCountdown(by: -1))
    timer.restart(at: 110)
    #expect(timer.remainingSeconds == 120)
    #expect(!timer.canMoveCountdown(by: -1))
}

@Test func aNewLengthInSettingsLeavesAStrictBreaksShortestLength() {
    var timer = strictBreak()
    timer.configure(workDuration: 60, breakDuration: 30, at: 10)
    #expect(!timer.canMoveCountdown(by: -60))
    timer.moveCountdown(by: 60, at: 10)
    timer.moveCountdown(by: -60, at: 10)
    #expect(timer.remainingSeconds == 110)
    #expect(!timer.canMoveCountdown(by: -1))
}

@Test func timeAwayEndsAStrictBreak() {
    var timer = strictBreak()
    // Locking the screen is the way out in an emergency.
    timer.tick(at: 10, activity: .unavailable)
    #expect(timer.phase == .working)
    timer.tick(at: 15, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
}

@Test func aBreakStartedByHandIsStrictToo() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 120, now: 0)
    timer.strictBreaks = true
    timer.startBreak(.long, at: 5, activity: .active)
    #expect(timer.breakKind == .long)
    #expect(!timer.canStopBreak)
    timer.endBreak(at: 6)
    #expect(timer.phase == .resting)
}

@Test func strictBreaksLeaveTheWorkIntervalAlone() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.strictBreaks = true
    // Only a break that has started is strict. Until then, it can be put off or brought closer as usual.
    timer.moveCountdown(by: -60, at: 0)
    #expect(timer.remainingSeconds == 19 * 60)
    timer.pause(until: nil, at: 0)
    #expect(timer.pauseReason == .manual)
}

@Test func aBreakStaysAsStrictAsItStarted() {
    var timer = strictBreak()
    // Turning the setting off, as Restore Defaults does too, is no way out of the break that's running.
    timer.strictBreaks = false
    timer.endBreak(at: 10)
    #expect(timer.phase == .resting)
    #expect(timer.tick(at: 120, activity: .active) == .finished)

    // The next break isn't strict, and turning the setting on during it doesn't make it so.
    timer.tick(at: 180, activity: .active)
    timer.strictBreaks = true
    #expect(timer.canStopBreak)
    timer.snoozeBreak(at: 190)
    #expect(timer.isSnoozed)
    // Once it comes back from the snooze, it's a new break, which is.
    timer.tick(at: 210, activity: .active)
    #expect(timer.phase == .resting)
    #expect(!timer.canStopBreak)
}

@Test func remindersCanBePausedOnceAStrictBreakHasRunOut() {
    var timer = strictBreak()
    // The app lets the tick finish a break that has run out before it pauses again.
    timer.pause(until: nil, at: 120)
    #expect(timer.tick(at: 120, activity: .active) == .finished)
    timer.pause(until: nil, at: 120)
    #expect(timer.pauseReason == .manual)
}

@Test func restartDuringAMeetingClearsThePendingBreak() {
    var timer = BreakTimer(workDuration: 120, breakDuration: 20, now: 0)
    timer.tick(at: 120, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    timer.setManuallyPaused(true, at: 121)
    timer.restart(at: 130)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 120)
    timer.tick(at: 135, activity: .meeting)
    #expect(timer.remainingSeconds == 115)
    timer.tick(at: 140, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 110)
}

@Test func theButtonsMoveTheCountdownAMinuteAtATime() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.moveCountdown(by: BreakTimer.countdownStep, at: 0)
    #expect(timer.formattedRemainingTime == "21:00")
    timer.moveCountdown(by: -BreakTimer.countdownStep, at: 0)
    #expect(timer.formattedRemainingTime == "20:00")
}

@Test func addingAMinuteBetweenBreaksMakesTheNextBreakComeAMinuteLater() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.tick(at: 5 * 60, activity: .active)
    let moved = timer.moveCountdown(by: 60, at: 5 * 60)
    #expect(moved)
    #expect(timer.remainingSeconds == 16 * 60)
    // The break was due at 20 minutes, and now comes at 21.
    #expect(timer.tick(at: 20 * 60, activity: .active) == nil)
    #expect(timer.tick(at: 21 * 60, activity: .active) == .started)
}

@Test func takingAMinuteBetweenBreaksMakesTheNextBreakComeAMinuteSooner() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.tick(at: 5 * 60, activity: .active)
    timer.moveCountdown(by: -60, at: 5 * 60)
    #expect(timer.remainingSeconds == 14 * 60)
    #expect(timer.tick(at: 19 * 60, activity: .active) == .started)
}

@Test func movingTheCountdownCountsTheTimeSinceTheLastTick() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    // With the sloth in the countdown's place, the last tick can be minutes before the click.
    timer.tick(at: 60, activity: .active)
    timer.moveCountdown(by: 60, at: 5 * 60)
    #expect(timer.remainingSeconds == 16 * 60)
    #expect(timer.tick(at: 21 * 60, activity: .active) == .started)
}

@Test func aMinuteCanBeTakenOnlyWithMoreThanAMinuteToGo() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.tick(at: 18 * 60 + 59, activity: .active)
    // With 1:01 to go, taking a minute leaves a second.
    #expect(timer.canMoveCountdown(by: -60))
    timer.tick(at: 19 * 60, activity: .active)
    // With 1:00 to go, it would leave nothing and start the break, so only adding is offered.
    #expect(!timer.canMoveCountdown(by: -60))
    #expect(timer.canMoveCountdown(by: 60))
    let moved = timer.moveCountdown(by: -60, at: 19 * 60)
    #expect(!moved)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
}

@Test func aMinuteTakenOnceTheCountdownHasRunBelowAMinuteIsTurnedDown() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.tick(at: 18 * 60 + 30, activity: .active)
    #expect(timer.canMoveCountdown(by: -60))
    // The click lands 40 seconds after the tick that offered it, with 50 seconds to go.
    let moved = timer.moveCountdown(by: -60, at: 19 * 60 + 10)
    #expect(!moved)
    // The break still comes when it was due.
    #expect(timer.tick(at: 20 * 60 - 1, activity: .active) == nil)
    #expect(timer.tick(at: 20 * 60, activity: .active) == .started)
}

@Test func aMinuteCanBeAddedOnlyUpTo99Minutes59Seconds() {
    // 99:59 is the longest length that Settings takes, and the countdown has room for two digits of minutes.
    var timer = BreakTimer(workDuration: 98 * 60 + 59, breakDuration: 120, now: 0)
    #expect(timer.canMoveCountdown(by: 60))
    timer.moveCountdown(by: 60, at: 0)
    #expect(timer.formattedRemainingTime == "99:59")
    #expect(!timer.canMoveCountdown(by: 60))
    let moved = timer.moveCountdown(by: 60, at: 0)
    #expect(!moved)
    #expect(timer.formattedRemainingTime == "99:59")
    // Taking a minute is still offered.
    #expect(timer.canMoveCountdown(by: -60))
}

@Test func aBreakCanBeMadeNoLongerThan99Minutes59Seconds() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, longBreakDuration: 98 * 60 + 59, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.tick(at: 60, activity: .active)
    // A minute makes the break 99:59 long, with 98:59 of it left.
    timer.moveCountdown(by: 60, at: 60)
    #expect(timer.formattedRemainingTime == "98:59")
    // Another would leave only 99:59, but make the break 100:59 long, which restarting it would start over at.
    #expect(!timer.canMoveCountdown(by: 60))
    let moved = timer.moveCountdown(by: 60, at: 60)
    #expect(!moved)
    timer.restart(at: 60)
    #expect(timer.formattedRemainingTime == "99:59")
}

@Test func addingAMinuteToABreakMakesItAMinuteLonger() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 30, activity: .active)
    // The click comes 10 seconds after the last tick, with 1:20 left.
    timer.moveCountdown(by: 60, at: 40)
    #expect(timer.formattedRemainingTime == "2:20")
    // The break now lasts 3 minutes, 40 seconds of which have gone, so the tide rises without going past full.
    #expect(timer.fractionOfBreakLeft(at: 40) == 140.0 / 180)
    #expect(timer.tick(at: 179, activity: .active) == nil)
    #expect(timer.tick(at: 180, activity: .active) == .finished)
}

@Test func aBreakMadeLongerThan10MinutesShowsTwoDigitsOfMinutes() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 9 * 60 + 30, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(timer.formattedBreakTime == "9:30")
    timer.moveCountdown(by: 60, at: 0)
    #expect(timer.formattedBreakTime == "10:30")
    // The break now lasts 10:30, and keeps two digits below 10:00 too, as a long break of 10 minutes or more does.
    timer.tick(at: 60, activity: .active)
    #expect(timer.formattedBreakTime == "09:30")
}

@Test func takingAMinuteFromABreakMakesItAMinuteShorter() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, longBreakDuration: 300, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.tick(at: 60, activity: .active)
    timer.moveCountdown(by: -60, at: 60)
    #expect(timer.remainingSeconds == 180)
    // 3 of the 4 minutes that the break now lasts are left.
    #expect(timer.fractionOfBreakLeft(at: 60) == 0.75)
    #expect(timer.tick(at: 240, activity: .active) == .finished)
}

@Test func takingAMinuteNeverEndsABreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 60, activity: .active)
    #expect(!timer.canMoveCountdown(by: -60))
    let moved = timer.moveCountdown(by: -60, at: 60)
    #expect(!moved)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 60)
}

@Test func aBreakThatHasRunOutIsLeftForTheTickToFinishRatherThanLengthened() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 100, activity: .active)
    #expect(timer.canMoveCountdown(by: 60))
    // The click lands as the break runs out, just before the tick that finishes it.
    let moved = timer.moveCountdown(by: 60, at: 120)
    #expect(!moved)
    #expect(timer.tick(at: 120, activity: .active) == .finished)
}

@Test func restartingABreakThatWasMadeLongerStartsItOverAtItsNewLength() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.moveCountdown(by: 60, at: 10)
    timer.restart(at: 20)
    #expect(timer.remainingSeconds == 180)
    #expect(timer.fractionOfBreakLeft(at: 20) == 1)
}

@Test func movingTheCountdownLeavesTheNextBreaksAsTheyWere() {
    var timer = BreakTimer(workDuration: 600, breakDuration: 120, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.moveCountdown(by: 60, at: 0)
    #expect(timer.tick(at: 660, activity: .active) == .started)
    timer.moveCountdown(by: 60, at: 660)
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    #expect(timer.tick(at: 840, activity: .active) == .finished)
    // The next work interval and break have the lengths that Settings gives them, and the cycle goes on as usual.
    #expect(timer.remainingSeconds == 600)
    #expect(timer.tick(at: 1440, activity: .active) == .started)
    #expect(timer.remainingSeconds == 120)
    #expect(timer.shortBreaksRemaining == 0)
    #expect(timer.tick(at: 1560, activity: .active) == .finished)
    #expect(timer.breakKind == .long)
}

@Test func aPausedCountdownWaitsAtItsNewTime() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.setManuallyPaused(true, at: 5 * 60)
    // Both buttons work while paused.
    #expect(timer.canMoveCountdown(by: 60))
    #expect(timer.canMoveCountdown(by: -60))
    // The countdown stopped at 15:00, and stays there however long the pause has lasted.
    timer.moveCountdown(by: 60, at: 15 * 60)
    #expect(timer.isManuallyPaused)
    #expect(timer.remainingSeconds == 16 * 60)
    timer.tick(at: 30 * 60, activity: .active)
    #expect(timer.remainingSeconds == 16 * 60)
    timer.moveCountdown(by: -60, at: 30 * 60)
    #expect(timer.isManuallyPaused)
    #expect(timer.remainingSeconds == 15 * 60)
}

@Test func aMinuteAddedToACountdownThatAMeetingHoldsAtZeroRunsBeforeTheBreakIsDueAgain() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // The work countdown runs out during a call, which keeps the break from starting.
    timer.tick(at: 20, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    // Nothing is left to take.
    #expect(!timer.canMoveCountdown(by: -60))
    timer.moveCountdown(by: 60, at: 25)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 60)
    // The call goes on, so a minute later it holds the break again.
    timer.tick(at: 84, activity: .meeting)
    #expect(timer.remainingSeconds == 1)
    timer.tick(at: 85, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
}

@Test func aSnoozeCanBeMadeLongerAndTheSnoozedBreakStillComes() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, longBreakDuration: 300, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.snoozeBreak(at: 10)
    timer.moveCountdown(by: 60, at: 10)
    #expect(timer.isSnoozed)
    #expect(timer.remainingSeconds == 180)
    #expect(timer.tick(at: 190, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 300)
}

@Test func theCountdownDoesntMoveOutsideWorkingHours() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.tick(at: 60, activity: .active, withinWorkingHours: false)
    // Each tick starts the countdown over at the full work interval, which would undo the move.
    #expect(!timer.canMoveCountdown(by: 60))
    let moved = timer.moveCountdown(by: 60, at: 60)
    #expect(!moved)
    #expect(timer.remainingSeconds == 20 * 60)
}

@Test func theCountdownDoesntMoveWhileTheMacIsAway() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.tick(at: 60, activity: .unavailable)
    // The return can start the countdown over at the full work interval, which would undo the move.
    #expect(!timer.canMoveCountdown(by: 60))
    #expect(!timer.canMoveCountdown(by: -60))
    let moved = timer.moveCountdown(by: 60, at: 60)
    #expect(!moved)
    #expect(timer.remainingSeconds == 19 * 60)
}

@Test func twoShortBreaksThenALongBreakRepeatAcrossWorkIntervals() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    #expect(timer.shortBreaksRemaining == 2)
    timer.tick(at: 10, activity: .active)
    #expect(timer.shortBreaksRemaining == 1)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 2)
    timer.tick(at: 12, activity: .active)
    timer.tick(at: 22, activity: .active)
    #expect(timer.shortBreaksRemaining == 0)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 2)
    timer.tick(at: 24, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.breakKind == .long)
    #expect(timer.formattedBreakTime == "0:08")

    // A meeting defers the due long break without consuming its slot, even when a break is asked for by hand while the
    // meeting goes on.
    timer.tick(at: 34, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    timer.startBreak(at: 35, activity: .meeting)
    #expect(timer.shortBreaksRemaining == 0)
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == .meeting)
    timer.tick(at: 40, activity: .active)
    #expect(timer.shortBreaksRemaining == 2)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 8)
    timer.tick(at: 48, activity: .active)
    timer.tick(at: 58, activity: .active)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 2)
}

@Test func aLongBreakTakenWhileAShortOneIsNextRunsForTheLongLength() {
    // 90 s rather than the 300 s default, so a break that ignored the setting would fail.
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    #expect(timer.breakKind == .short)
    timer.startBreak(.long, at: 5, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)

    // A short break would have ended at 15 s. This one ends 90 s after it started.
    timer.tick(at: 94, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 1)
    #expect(timer.tick(at: 95, activity: .active) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
}

@Test func aLongBreakTakenWhileAShortOneIsNextStartsANewCycle() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 1)
    #expect(timer.shortBreaksRemaining == 1)

    // The short break taken before it no longer counts, so both short breaks come before the next long one.
    timer.startBreak(.long, at: 2, activity: .active)
    #expect(timer.shortBreaksRemaining == 2)
    timer.endBreak(at: 3)
    #expect(timer.breakKind == .short)
    timer.startBreak(at: 4, activity: .active)
    timer.endBreak(at: 5)
    #expect(timer.breakKind == .short)
    timer.startBreak(at: 6, activity: .active)
    timer.endBreak(at: 7)
    #expect(timer.breakKind == .long)
}

@Test func aLongBreakTakenJustAsTheWorkIntervalRunsOutIsLongAndStartsANewCycle() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    // One short break comes and goes, so a new cycle shows as the count going back up.
    timer.tick(at: 10, activity: .active)
    timer.tick(at: 15, activity: .active)
    #expect(timer.shortBreaksRemaining == 1)

    // The request comes exactly at the next deadline. Ticking with its sample and then asking for a long break,
    // as the menu used to, started the scheduled short break on the tick and dropped the request.
    timer.startBreak(.long, at: 25, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
    #expect(timer.shortBreaksRemaining == 2)
}

@Test func aBreakTakenJustAsTheWorkIntervalRunsOutIsTheScheduledOneCountedOnce() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.startBreak(at: 10, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 5)
    // The tick for the sample starts the break, and the request doesn't start or count another.
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func aBreakTakenWhileALongOneIsNextIsLongAndStartsANewCycle() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    // Both short breaks of the cycle come and go, so the long break is next.
    timer.tick(at: 10, activity: .active)
    timer.tick(at: 15, activity: .active)
    timer.tick(at: 25, activity: .active)
    timer.tick(at: 30, activity: .active)
    #expect(timer.breakKind == .long)
    #expect(timer.shortBreaksRemaining == 0)

    // A request without a kind takes the scheduled one, which isn't always short.
    timer.startBreak(at: 33, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
    #expect(timer.shortBreaksRemaining == 2)
}

@Test func aMeetingThatJustStartedKeepsABreakTakenByHandFromStarting() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    // A call starts after the menu opened, and the fresh sample for the request finds it.
    timer.startBreak(.long, at: 4, activity: .meeting)
    #expect(timer.phase == .working)
    // As on any tick, the call doesn't stop the countdown before the deadline.
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 6)

    // At the deadline the call holds the break, as it would on a tick.
    timer.startBreak(.long, at: 10, activity: .meeting)
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == .meeting)

    // The request isn't remembered: when the call ends, the held break is the scheduled short one.
    #expect(timer.tick(at: 11, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 5)
}

@Test func aLongBreakTakenWhileRemindersArePausedDoesNotStart() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    // One short break comes and goes, so a long break that slipped through would put the count back up to 2.
    timer.tick(at: 10, activity: .active)
    timer.tick(at: 15, activity: .active)
    #expect(timer.shortBreaksRemaining == 1)
    timer.tick(at: 20, activity: .active)
    timer.setManuallyPaused(true, at: 20)

    // The request comes when the interval would have run out without the pause, and its sample finds no meeting,
    // but the pause still keeps the break from starting.
    timer.startBreak(.long, at: 25, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == .manual)
    #expect(timer.shortBreaksRemaining == 1)
    // The countdown stays where the pause held it, at the 5 seconds left at 20 s.
    #expect(timer.remainingSeconds == 5)
}

@Test func aLongBreakTakenJustAsAMeetingReleasesTheHeldBreakIsLong() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.tick(at: 10, activity: .meeting)
    #expect(timer.pauseReason == .meeting)

    // The call ends just before the request, so the request's own sample releases the held short break. The long
    // break asked for starts in its place.
    timer.startBreak(.long, at: 30, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
}

@Test func aLongBreakTakenDuringAShortOneLeavesItToFinishOnSchedule() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.tick(at: 10, activity: .active)
    timer.tick(at: 12, activity: .active)
    // The request can arrive just after the short break started on its own.
    timer.startBreak(.long, at: 13, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .short)
    // The short break still counts toward the cycle, rather than the request starting a new one.
    #expect(timer.shortBreaksRemaining == 1)
    // The request doesn't tick the break either, so the 3 seconds left at 12 s are still on the countdown.
    #expect(timer.remainingSeconds == 3)

    // Nor does a request as the break runs out end it, so the regular tick reports the finish and its sound can play.
    timer.startBreak(.long, at: 15, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.tick(at: 15, activity: .active) == .finished)
}

@Test func aLongBreakTakenWhileLongBreaksAreOffLeavesTheScheduledBreak() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, longBreaksEnabled: false, now: 0)
    // The request is ignored, but its sample still runs the countdown.
    timer.startBreak(.long, at: 4, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 6)

    // At the deadline the scheduled short break starts, as it would on any tick.
    timer.startBreak(.long, at: 10, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 5)
}

@Test func aLongBreakCanStillBeTakenOutsideWorkingHours() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 5, longBreakDuration: 90,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    // Working hours only keep breaks from coming due, so one asked for by hand still starts.
    timer.startBreak(.long, at: 4, activity: .active, withinWorkingHours: false)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)

    // The request's sample still applies, so once the break ends, the countdown waits for working hours.
    timer.endBreak(at: 5)
    #expect(timer.pauseReason == .outsideWorkingHours)
}

@Test func editingTheFrequencyRecountsTheShortBreaksStillToCome() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(at: 1, activity: .active)
    timer.endBreak(at: 2)
    timer.startBreak(at: 3, activity: .active)

    // Two short breaks have started, so lowering the target to one makes the long break next.
    timer.configure(workDuration: 60, breakDuration: 10, shortBreaksBeforeLongBreak: 1, at: 4)
    #expect(timer.shortBreaksRemaining == 0)
    timer.endBreak(at: 5)
    #expect(timer.breakKind == .long)

    // Raising the target again preserves both short breaks already taken.
    timer.configure(workDuration: 60, breakDuration: 10, shortBreaksBeforeLongBreak: 4, at: 6)
    #expect(timer.shortBreaksRemaining == 2)
    #expect(timer.breakKind == .short)
}

@Test func frequencyAndLengthEditsPreserveProgressAndTheActiveBreak() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 600,
                           shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 1)
    timer.tick(at: 20, activity: .active)

    // Lowering the count after the first short break makes the next break long.
    timer.configure(workDuration: 60, breakDuration: 10, shortBreaksBeforeLongBreak: 1, at: 20)
    #expect(timer.remainingSeconds == 41)
    #expect(timer.breakKind == .long)
    #expect(timer.formattedBreakTime == "10:00")
    timer.startBreak(at: 20, activity: .active)
    timer.configure(workDuration: 60, breakDuration: 10, longBreakDuration: 90, at: 21)
    timer.tick(at: 21, activity: .active)
    #expect(timer.formattedBreakTime == "09:59")
    timer.restart(at: 22)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 600)

    // Stopping early or sleeping ends exactly one slot, just like natural expiry.
    timer.endBreak(at: 23)
    timer.startBreak(at: 24, activity: .active)
    #expect(timer.breakKind == .short)
    timer.tick(at: 25, activity: .unavailable)
    timer.tick(at: 80, activity: .active)
    timer.startBreak(at: 80, activity: .active)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
}

/// A timer with a minute's work between breaks and one 10-second short break before each 5-minute long one. Its short
/// break is taken at 0 s and stopped at 9 s, so the long break is next, at the end of the work interval that follows.
private func longBreakNext() -> BreakTimer {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 1, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 9)
    return timer
}

@Test func timeAwayShorterThanTheNextLongBreakKeepsItNext() {
    var timer = longBreakNext()
    // The short break ended at 9 s, so the minute's work interval comes due at 69 s.
    timer.tick(at: 30, activity: .active)
    #expect(timer.remainingSeconds == 39)

    // Locking the screen from 30 s until 329 s, a second short of the long break's 5 minutes, restarts the work
    // interval but not the cycle.
    timer.tick(at: 30, activity: .unavailable)
    timer.tick(at: 329, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
    #expect(timer.breakKind == .long)

    timer.tick(at: 389, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 300)
}

@Test func anHourAwayWithTheMacAsleepCountsAsTheNextLongBreak() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    // Both short breaks of the cycle come and go, so the long break is next.
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 9)
    timer.startBreak(at: 20, activity: .active)
    timer.endBreak(at: 29)
    #expect(timer.breakKind == .long)

    // Off to lunch at 40 s, with the lid closed for an hour. Like the app's uptime, `now` stands still while the Mac
    // sleeps, so only the continuous clock, which counts the sleep, can tell the hour from a second. An earlier
    // sleep already put it 1000 s ahead of `now`, so only its own two readings measure the hour.
    timer.tick(at: 40, activity: .unavailable, continuousTime: 1040)
    // A return that counts as the long break isn't a break finishing, so no end sound plays on unlock and VoiceOver
    // doesn't say a break is over.
    #expect(timer.tick(at: 41, activity: .active, continuousTime: 4641) == nil)
    // The hour counts as the long break, so a new cycle starts with both of its short breaks to come.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 2)
    // The work interval starts over, and the break at its end is short.
    #expect(timer.remainingSeconds == 60)
    #expect(timer.tick(at: 101, activity: .active, continuousTime: 4701) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 10)
}

@Test func aSecondAwayAfterAnEarlierSleepDoesntCountAsTheLongBreak() {
    var timer = longBreakNext()
    #expect(timer.breakKind == .long)

    // An earlier sleep put the continuous clock 1000 s ahead of `now`, which stood still through it. Locking the
    // screen from 20 s to 21 s is a second on either clock, but from `now` at the lock to the continuous clock at the
    // unlock it would look like 1001 s, more than the long break's 5 minutes.
    timer.tick(at: 20, activity: .unavailable, continuousTime: 1020)
    timer.tick(at: 21, activity: .active, continuousTime: 1021)
    #expect(timer.breakKind == .long)
}

@Test func theWorkCountdownRunsOnNowRatherThanTheContinuousClock() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, now: 0)
    // The Mac sleeps for an hour between these ticks, but the app never saw the sleep begin, so both ticks find it
    // active. `now` stands still through the sleep while the continuous clock counts it. A sleep the app never saw
    // begin mustn't count as work time, or the hour would use up the work interval and start a break on wake.
    timer.tick(at: 0, activity: .active, continuousTime: 0)
    timer.tick(at: 1, activity: .active, continuousTime: 3601)
    #expect(timer.remainingSeconds == 59)
}

@Test func separateTimesAwayDontAddUpToTheLongBreak() {
    // The work interval is long enough that a minute back at work doesn't bring a break.
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 1, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 9)
    #expect(timer.breakKind == .long)

    // Locking the screen for 3 minutes falls short of the long break's 5.
    timer.tick(at: 20, activity: .unavailable)
    timer.tick(at: 200, activity: .active)
    #expect(timer.breakKind == .long)

    // After a minute back at work, another 3 minutes away is a rest of its own, so the 6 minutes away in all don't
    // count as the long break.
    timer.tick(at: 260, activity: .unavailable)
    timer.tick(at: 440, activity: .active)
    #expect(timer.breakKind == .long)
}

@Test(arguments: [ActivityState.active, .meeting, .appInFront("Factorio")])
func timeAwayForExactlyTheLongBreaksLengthCountsAsIt(activityOnReturn: ActivityState) {
    var timer = longBreakNext()
    #expect(timer.breakKind == .long)

    // From 30 s to 330 s is the long break's 5 minutes to the second, which is enough. Unlocking straight into a call
    // whose first sample finds a meeting is a return too: the person is back, and a meeting only holds a break that's
    // due. So is unlocking with a game that holds breaks still in front.
    timer.tick(at: 30, activity: .unavailable)
    timer.tick(at: 330, activity: activityOnReturn)
    // A new cycle starts, with its one short break to come.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func timeAwayStartsAtTheFirstTickWhileAway() {
    var timer = longBreakNext()
    #expect(timer.breakKind == .long)

    // The screen locks at 20 s, the display sleeps at 30 s and wakes behind the lock screen at 3500 s, and the screen
    // is unlocked at 3600 s. Each of these ticks the timer, and only the unlock is a return.
    timer.tick(at: 20, activity: .unavailable)
    timer.tick(at: 30, activity: .unavailable)
    timer.tick(at: 3500, activity: .unavailable)
    timer.tick(at: 3600, activity: .active)
    // Counted from the last tick while away, the 100 s would fall short of the long break.
    #expect(timer.breakKind == .short)
}

@Test func timeAwayThatEndsTheLastShortBreakCanCountAsTheLongBreak() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 1, now: 0)
    #expect(timer.tick(at: 60, activity: .active) == .started)
    #expect(timer.breakKind == .short)

    // The screen locks during the cycle's only short break. That ends the break without a finish, so its end sound
    // doesn't play, and makes the long break next.
    #expect(timer.tick(at: 65, activity: .unavailable) == nil)
    #expect(timer.phase == .working)
    #expect(timer.breakKind == .long)

    // What's next on return decides, so the hour away counts as the long break.
    timer.tick(at: 3665, activity: .active)
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func timeAwayWhileAShortBreakIsNextKeepsThePlaceInTheCycle() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 9)
    #expect(timer.shortBreaksRemaining == 2)

    // An hour away doesn't take the long break early: the cycle still has the same two short breaks to go.
    timer.tick(at: 20, activity: .unavailable)
    timer.tick(at: 3620, activity: .active)
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 2)
}

@Test func timeAwayWhileRemindersArePausedCanCountAsTheLongBreak() {
    var timer = longBreakNext()
    timer.setManuallyPaused(true, at: 20)

    // Paused reminders or not, the person rested for the hour they were away.
    timer.tick(at: 30, activity: .unavailable)
    timer.tick(at: 3630, activity: .active)
    // So a new cycle starts, with its one short break to come.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    // The pause goes on until it's resumed.
    #expect(timer.pauseReason == .manual)
}

@Test(arguments: [true, false])
func aNightAwayOutsideWorkingHoursCanCountAsTheLongBreak(withinWorkingHoursOnReturn: Bool) {
    var timer = longBreakNext()
    // Working hours end with the long break next, and then the screen locks for the night.
    timer.tick(at: 20, activity: .active, withinWorkingHours: false)
    timer.tick(at: 30, activity: .unavailable, withinWorkingHours: false)

    // Back the next morning, the first break of the day is short rather than long. That holds whether the screen is
    // unlocked once working hours have begun or a little before, such as at 08:55 for a 09:00 start: the night away
    // ends at the unlock either way.
    timer.tick(at: 50_000, activity: .active, withinWorkingHours: withinWorkingHoursOnReturn)
    // A new cycle starts, with its one short break to come.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func theLongBreaksLengthOnReturnDecidesWhetherTimeAwayCountsAsIt() {
    var timer = longBreakNext()
    timer.tick(at: 30, activity: .unavailable)
    // The long break grows from 5 minutes to 15 during 10 minutes away.
    timer.configure(workDuration: 60, breakDuration: 10, longBreakDuration: 900, at: 100)
    timer.tick(at: 630, activity: .active)
    // Long enough for the old length, but not for the long break that's next now.
    #expect(timer.breakKind == .long)
    #expect(timer.formattedBreakTime == "15:00")
}

@Test func aBreakTakenOnReturningFromTimeAwayThatCountsAsTheLongBreakIsShort() {
    var timer = longBreakNext()
    #expect(timer.breakKind == .long)
    timer.tick(at: 30, activity: .unavailable, continuousTime: 30)

    // The request's own sample is the first since the hour away. The scheduled break it asks for is read after that
    // sample, so it's the new cycle's short break, of 10 seconds, rather than the long break that was next before.
    timer.startBreak(at: 31, activity: .active, continuousTime: 3630)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 10)
}

@Test func withLongBreaksOffEveryBreakIsShort() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8,
                           shortBreaksBeforeLongBreak: 1, longBreaksEnabled: false, now: 0)
    for cycle in 0..<4 {
        let start = Double(cycle) * 12
        #expect(timer.breakKind == .short)
        #expect(timer.formattedBreakTime == "0:02")
        timer.tick(at: start + 10, activity: .active)
        #expect(timer.phase == .resting)
        #expect(timer.breakKind == .short)
        #expect(timer.remainingSeconds == 2)
        timer.tick(at: start + 12, activity: .active)
        #expect(timer.phase == .working)
    }
}

@Test func turningLongBreaksOffMidCycleAndBackOnStartsANewCycle() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 1)
    timer.startBreak(at: 2, activity: .active)
    timer.endBreak(at: 3)
    #expect(timer.breakKind == .long)

    // The due long break becomes short, and short breaks stop counting toward one.
    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: false, at: 4)
    #expect(timer.shortBreaksRemaining == 2)
    #expect(timer.breakKind == .short)
    timer.startBreak(at: 4, activity: .active)
    #expect(timer.remainingSeconds == 10)
    timer.endBreak(at: 5)
    timer.startBreak(at: 6, activity: .active)

    // Turning long breaks back on during a short break counts neither that break nor earlier ones.
    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: true, at: 7)
    #expect(timer.shortBreaksRemaining == 2)
    timer.endBreak(at: 8)
    #expect(timer.breakKind == .short)
    timer.startBreak(at: 9, activity: .active)
    timer.endBreak(at: 10)
    timer.startBreak(at: 11, activity: .active)
    timer.endBreak(at: 12)
    #expect(timer.breakKind == .long)
}

@Test func turningLongBreaksOffAndBackOnBetweenBreaksStartsANewCycle() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 2, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 1)
    timer.startBreak(at: 2, activity: .active)
    timer.endBreak(at: 3)
    #expect(timer.breakKind == .long)

    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: false, at: 4)
    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: true, at: 5)
    #expect(timer.shortBreaksRemaining == 2)
    #expect(timer.breakKind == .short)
}

@Test func turningLongBreaksOffKeepsALongBreakInProgress() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300,
                           shortBreaksBeforeLongBreak: 1, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 1)
    timer.startBreak(at: 2, activity: .active)
    #expect(timer.breakKind == .long)

    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: false, at: 3)
    timer.tick(at: 3, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 299)
    timer.restart(at: 4)
    #expect(timer.remainingSeconds == 300)

    timer.tick(at: 304, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.breakKind == .short)
    timer.startBreak(at: 305, activity: .active)
    #expect(timer.remainingSeconds == 10)
    timer.tick(at: 315, activity: .active)
    #expect(timer.phase == .working)
    #expect(timer.breakKind == .short)
}

@Test func tickReportsEachBreakStartingAndRunningItsFullLength() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 5,
                           shortBreaksBeforeLongBreak: 1, now: 0)
    var reported: [Int: BreakTransition] = [:]
    var kinds: [Int: BreakKind] = [:]
    for second in 1...27 {
        let kind = timer.breakKind
        if let transition = timer.tick(at: Double(second), activity: .active) {
            reported[second] = transition
            kinds[second] = kind
        }
        if second == 22 { #expect(timer.breakKind == .long) }
    }
    #expect(reported == [10: .started, 12: .finished, 22: .started, 27: .finished])
    // The kind just before a tick names the break it starts or finishes, which VoiceOver announces.
    #expect(kinds == [10: .short, 12: .short, 22: .long, 27: .long])

    // A tick long overdue, say after the Mac was busy, starts the full break but doesn't also finish it.
    #expect(timer.tick(at: 100, activity: .active) == .started)
    #expect(timer.remainingSeconds == 2)
    #expect(timer.tick(at: 102, activity: .active) == .finished)
}

@Test func stoppingRestartingOrSteppingAwayDuringABreakIsNotAFinish() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.restart(at: 3)
    #expect(timer.tick(at: 5, activity: .active) == nil)
    timer.endBreak(at: 6)
    #expect(timer.tick(at: 8, activity: .active) == nil)

    // Time away ends the break without a finish, even once its full length has passed.
    #expect(timer.tick(at: 26, activity: .active) == .started)
    #expect(timer.tick(at: 40, activity: .unavailable) == nil)
    #expect(timer.phase == .working)
    #expect(timer.tick(at: 100, activity: .active) == nil)
    #expect(timer.remainingSeconds == 20)
}

@Test func stoppingABreakJustBeforeItRunsOutIsNotAFinish() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    #expect(timer.tick(at: 60, activity: .active) == .started)
    timer.tick(at: 79, activity: .active)
    // The click lands just before the break would have run out at 80 s.
    timer.endBreak(at: 79.95)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
    // The tick that would have finished it finds none, so no end sound plays and VoiceOver doesn't say it's over.
    #expect(timer.tick(at: 80, activity: .active) == nil)
    #expect(timer.phase == .working)
}

@Test(arguments: [80, 80.05])
func stoppingABreakThatHasRunOutLeavesItToFinish(stopTime: TimeInterval) {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    #expect(timer.tick(at: 60, activity: .active) == .started)
    timer.tick(at: 79, activity: .active)
    // The click lands as the break runs out at 80 s or just after, before the tick that would have ended it.
    timer.endBreak(at: stopTime)
    #expect(timer.phase == .resting)
    // It ran its full length, so the tick finishes it: the end sound plays if it's on, and VoiceOver says it's over.
    #expect(timer.tick(at: stopTime, activity: .active) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
}

@Test func restartingABreakJustBeforeItRunsOutStartsItOver() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    #expect(timer.tick(at: 60, activity: .active) == .started)
    timer.tick(at: 79, activity: .active)
    // The click lands just before the break would have run out at 80 s, so the same break starts over at its full
    // length.
    timer.restart(at: 79.95)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 20)
    // The tick that would have finished it finds the break started over, so no end sound plays and VoiceOver doesn't
    // say it's over.
    #expect(timer.tick(at: 80, activity: .active) == nil)
    #expect(timer.phase == .resting)
    // The break started over runs its full 20 s from the click, to 99.95 s, and finishes then, once. The ticks keep
    // clear of 99.95 s itself, where rounding could put the end on either side.
    #expect(timer.tick(at: 99.9, activity: .active) == nil)
    #expect(timer.tick(at: 100, activity: .active) == .finished)
    #expect(timer.phase == .working)
}

@Test(arguments: [80, 80.05])
func restartingABreakThatHasRunOutLeavesItToFinish(restartTime: TimeInterval) {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    #expect(timer.tick(at: 60, activity: .active) == .started)
    timer.tick(at: 79, activity: .active)
    // The click lands as the break runs out at 80 s or just after, before the tick that would have ended it. The
    // break isn't started over: it's still the one the tick at 79 s left a second of.
    timer.restart(at: restartTime)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 1)
    // It ran its full length, so the tick finishes it: the end sound plays if it's on, and VoiceOver says it's over.
    // The work interval starts at its full length, as it does for the link, which ticks before it restarts.
    #expect(timer.tick(at: restartTime, activity: .active) == .finished)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 60)
}

// While the menu is closed, the app reads the camera and microphone only on the ticks for which this is true.
@Test func breakIsDueAtTheEndOfTheWorkInterval() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 10, activity: .active)
    #expect(!timer.isBreakDue(at: 19.5))
    #expect(timer.isBreakDue(at: 20))
    timer.tick(at: 20, activity: .active)
    #expect(!timer.isBreakDue(at: 21))
}

@Test func breakHeldByAMeetingStaysDue() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .meeting)
    // Every later tick can start the held break.
    #expect(timer.isBreakDue(at: 20.25))
    #expect(timer.isBreakDue(at: 3600))
}

@Test func aBreakThatAMeetingHoldsRechecksEverySecond() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    // Nothing reports the end of a call (see `timeUntilNextTick`), so this poll starts the held break, within about a
    // second.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == 1)
    // It keeps polling for as long as the call goes on. Check it's still held: a break that had just started would
    // also tick after a second.
    timer.tick(at: 21, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    #expect(timeUntilNextTick(of: timer, countdown: .always) == 1)
}

@Test func aBreakStaysDueWhileACallHoldsItAndThroughoutItsGracePeriod() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, now: 0)
    timer.tick(at: 20, activity: .meeting)
    // The tick that finds the call over starts the grace period rather than the break, but its sample decides that
    // just the same.
    #expect(timer.isBreakDue(at: 30))
    timer.tick(at: 30, activity: .active)
    // So does the sample of each tick during the grace period, so that a call that starts again holds the break again
    // also while the menu is closed.
    #expect(timer.isBreakDue(at: 31))
    #expect(timer.isBreakDue(at: 40))
    // A pause by hand holds the grace period, so no sample decides the break then.
    timer.setManuallyPaused(true, at: 35)
    #expect(!timer.isBreakDue(at: 36))
}

/// What the app shows after a tick, apart from whether the menu can start a break.
private struct Shown: Equatable {
    let transition: BreakTransition?
    let phase: BreakPhase
    let breakKind: BreakKind
    let shortBreaksRemaining: Int
    let remainingSeconds: Int
    let pauseReason: PauseReason?
    /// For each choice of when the menu bar shows the countdown.
    let timesUntilNextTick: [TimeInterval?]

    init(_ timer: BreakTimer, after transition: BreakTransition?) {
        self.transition = transition
        phase = timer.phase
        breakKind = timer.breakKind
        shortBreaksRemaining = timer.shortBreaksRemaining
        remainingSeconds = timer.remainingSeconds
        pauseReason = timer.pauseReason
        timesUntilNextTick = MenuBarCountdown.allCases.map { timeUntilNextTick(of: timer, countdown: $0) }
    }
}

/// Ticks a copy of `timer` at `now` with `activity`, then a second later with `next`, by default `.active` as
/// `isBreakDue` does, so that a stored meeting that changed the next tick's outcome would fail. `timer` stays as it
/// was for the next comparison.
private func shown(ticking timer: BreakTimer, at now: TimeInterval, activity: ActivityState,
                   then next: ActivityState = .active, withinWorkingHours: Bool = true) -> [Shown] {
    var timer = timer
    let first = timer.tick(at: now, activity: activity, withinWorkingHours: withinWorkingHours)
    let afterFirst = Shown(timer, after: first)
    let second = timer.tick(at: now + 1, activity: next, withinWorkingHours: withinWorkingHours)
    return [afterFirst, Shown(timer, after: second)]
}

// While the menu is closed and the Mac isn't away, the app reports `.active` on ticks that can't start a break,
// without reading the camera and microphone. That's only right if a meeting would change nothing those ticks show,
// or the tick after them.
@Test func aMeetingChangesNothingShownOnATickThatCannotStartABreak() {
    // Half a second before the deadline, the countdown runs on. If the call then ends, the next tick starts the break.
    var almostDue = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    almostDue.tick(at: 5, activity: .active)
    #expect(!almostDue.isBreakDue(at: 19.5))
    let callEnds = shown(ticking: almostDue, at: 19.5, activity: .meeting)
    #expect(callEnds == shown(ticking: almostDue, at: 19.5, activity: .active))
    #expect(callEnds[1].transition == .started)
    // If the call goes on past the deadline, the next tick holds the break at zero.
    let callGoesOn = shown(ticking: almostDue, at: 19.5, activity: .meeting, then: .meeting)
    #expect(callGoesOn == shown(ticking: almostDue, at: 19.5, activity: .active, then: .meeting))
    #expect(callGoesOn[1].pauseReason == .meeting)

    // Partway through a work interval, the countdown runs on during a call.
    var working = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    working.tick(at: 5, activity: .active)
    #expect(!working.isBreakDue(at: 10.25))
    #expect(shown(ticking: working, at: 10.25, activity: .meeting)
        == shown(ticking: working, at: 10.25, activity: .active))

    // A break finishes on schedule, including on the tick that ends it, and counts toward the cycle.
    var resting = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    resting.tick(at: 20, activity: .active)
    #expect(resting.phase == .resting)
    #expect(!resting.isBreakDue(at: 22))
    #expect(shown(ticking: resting, at: 22, activity: .meeting) == shown(ticking: resting, at: 22, activity: .active))
    #expect(!resting.isBreakDue(at: 25))
    #expect(shown(ticking: resting, at: 25, activity: .meeting) == shown(ticking: resting, at: 25, activity: .active))

    // Outside working hours, long after the old deadline, the countdown waits at the full interval.
    var outside = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    outside.tick(at: 5, activity: .active, withinWorkingHours: false)
    #expect(!outside.isBreakDue(at: 30, withinWorkingHours: false))
    #expect(shown(ticking: outside, at: 30, activity: .meeting, withinWorkingHours: false)
        == shown(ticking: outside, at: 30, activity: .active, withinWorkingHours: false))

    // Pausing by hand takes over from a meeting that holds a due break, and the break stays held at zero.
    var paused = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    paused.tick(at: 20, activity: .meeting)
    paused.setManuallyPaused(true, at: 25)
    #expect(paused.pauseReason == .manual)
    #expect(!paused.isBreakDue(at: 30))
    var afterMeeting = paused, afterActive = paused
    let meetingTick = afterMeeting.tick(at: 30, activity: .meeting)
    let activeTick = afterActive.tick(at: 30, activity: .active)
    #expect(Shown(afterMeeting, after: meetingTick) == Shown(afterActive, after: activeTick))
    // While reminders are paused by hand, the pause hides what the tick stored. Resuming is where a stored meeting
    // could still count, as whether the tick after resuming starts out paused, so both copies resume first.
    afterMeeting.setManuallyPaused(false, at: 30.5)
    afterActive.setManuallyPaused(false, at: 30.5)
    let resumedAfterMeeting = afterMeeting.tick(at: 31, activity: .active)
    let resumedAfterActive = afterActive.tick(at: 31, activity: .active)
    #expect(resumedAfterMeeting == .started)
    #expect(Shown(afterMeeting, after: resumedAfterMeeting) == Shown(afterActive, after: resumedAfterActive))
}

// As above, for a pause by hand during a call that holds the break, with a grace period. The ticks while reminders are
// paused read the camera and microphone only while the menu is open, so whether they found the call can't decide
// whether the break waits out the grace period once they're resumed.
@Test func aMeetingFoundWhileRemindersArePausedChangesNothingAboutTheGracePeriod() {
    var paused = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, appGracePeriod: 15, now: 0)
    paused.tick(at: 20, activity: .meeting)
    paused.setManuallyPaused(true, at: 25)
    #expect(!paused.isBreakDue(at: 30))
    var afterMeeting = paused, afterActive = paused
    afterMeeting.tick(at: 30, activity: .meeting)
    afterActive.tick(at: 30, activity: .active)
    afterMeeting.setManuallyPaused(false, at: 30.5)
    afterActive.setManuallyPaused(false, at: 30.5)
    // Both resume where the pause found the break: held by the call, which a tick then finds over, so both wait out
    // the grace period after a meeting.
    let resumedAfterMeeting = afterMeeting.tick(at: 31, activity: .active)
    let resumedAfterActive = afterActive.tick(at: 31, activity: .active)
    #expect(resumedAfterMeeting == nil)
    #expect(afterMeeting.remainingSeconds == 10)
    #expect(Shown(afterMeeting, after: resumedAfterMeeting) == Shown(afterActive, after: resumedAfterActive))
}

@Test func meetingBeforeTheDeadlineDoesNotDelayTheDueBreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // A call that began mid-interval doesn't pause the countdown, so the break is due on time.
    // The tick at the deadline then reads the camera and microphone again, rather than going by this earlier reading.
    timer.tick(at: 10, activity: .meeting)
    #expect(!timer.isBreakDue(at: 19.5))
    #expect(timer.isBreakDue(at: 20))
}

@Test func pausedRemindersHaveNoBreakDue() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 10, activity: .active)
    timer.setManuallyPaused(true, at: 10)
    // The deadline passes on the clock, but a paused countdown can't start a break.
    #expect(!timer.isBreakDue(at: 30))
    // Resuming keeps the 10 seconds that were left.
    timer.setManuallyPaused(false, at: 30)
    #expect(!timer.isBreakDue(at: 39))
    #expect(timer.isBreakDue(at: 40))
}

@Test func aPauseByHandMinutesAfterTheLastTickKeepsTheWorkDoneSinceThen() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 0, activity: .active)
    // With the sloth in the countdown's place, the app can sleep until the break is due, so nothing ticks in the 5
    // minutes before reminders are paused, such as while the chooser for the pause's end is open.
    timer.setManuallyPaused(true, at: 5 * 60)
    // The countdown stops at the 15 minutes left then, not at the 20 that the last tick left it at.
    #expect(timer.remainingSeconds == 15 * 60)
    // The app ticks after pausing, which the pause holds the countdown through.
    timer.tick(at: 5 * 60, activity: .active)
    #expect(timer.remainingSeconds == 15 * 60)

    // Resumed an hour later, the countdown goes on from those 15 minutes, so the break isn't 5 minutes late.
    timer.setManuallyPaused(false, at: 65 * 60)
    timer.tick(at: 65 * 60, activity: .active)
    #expect(timer.remainingSeconds == 15 * 60)
    #expect(!timer.isBreakDue(at: 80 * 60 - 1))
    #expect(timer.tick(at: 80 * 60, activity: .active) == .started)
}

@Test func aPauseByHandDuringACallKeepsTheWorkDoneSinceTheLastTick() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    // A call only holds a break that's due, so the countdown runs on through one that starts 20 minutes before.
    timer.tick(at: 0, activity: .meeting)
    #expect(timer.pauseReason == nil)
    // The 5 minutes of the call before the pause count toward the break, as they would on a tick.
    timer.setManuallyPaused(true, at: 5 * 60)
    #expect(timer.remainingSeconds == 15 * 60)
}

@Test func aPauseByHandLeavesACountdownThatsHeldAtItsFullLength() {
    // Outside working hours the countdown waits at its full length, so the 5 minutes since the last tick weren't work
    // toward the break.
    var outsideWorkingHours = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    outsideWorkingHours.tick(at: 0, activity: .active, withinWorkingHours: false)
    outsideWorkingHours.setManuallyPaused(true, at: 5 * 60)
    #expect(outsideWorkingHours.remainingSeconds == 20 * 60)
    // The hours begin while reminders are paused, which doesn't start the countdown over, so resuming finds it where
    // the pause held it.
    outsideWorkingHours.tick(at: 10 * 60, activity: .active)
    outsideWorkingHours.setManuallyPaused(false, at: 15 * 60)
    outsideWorkingHours.tick(at: 15 * 60, activity: .active)
    #expect(outsideWorkingHours.remainingSeconds == 20 * 60)

    // Time away holds it where it was, here at its full length too.
    var away = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    away.tick(at: 0, activity: .unavailable)
    away.setManuallyPaused(true, at: 5 * 60)
    #expect(away.remainingSeconds == 20 * 60)
}

@Test func firstTickAfterTimeAwayHasNoBreakDue() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .unavailable)
    // The old deadline has passed, but returning restarts the interval instead of starting a break.
    #expect(!timer.isBreakDue(at: 100))
    timer.tick(at: 100, activity: .active)
    #expect(!timer.isBreakDue(at: 119))
    #expect(timer.isBreakDue(at: 120))
}

@Test func theCountdownGoesOnAfterTimeAwayShorterThanAShortBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    // With the sloth in the countdown's place, nothing ticks before the screen locks 10 seconds before the break. The
    // time until then is work all the same.
    timer.tick(at: 1190, activity: .unavailable)
    #expect(timer.pauseReason == .unavailable)
    #expect(timer.formattedRemainingTime == "00:10")
    // A countdown that stands still isn't about to reach a break, and needs no ticks.
    #expect(MenuBarCountdown.always.isShown(for: timer))
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)

    // The display goes to sleep behind the lock screen, past the old deadline, and no break starts.
    #expect(timer.tick(at: 1201, activity: .unavailable) == nil)
    #expect(timer.phase == .working)
    #expect(!timer.canStartBreak)
    #expect(timer.remainingSeconds == 10)

    // Back after 15 seconds, the countdown runs on from the 10 that were left.
    #expect(!timer.isBreakDue(at: 1205))
    #expect(timer.tick(at: 1205, activity: .active) == nil)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 10)
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 10)
    #expect(timer.tick(at: 1214, activity: .active) == nil)
    #expect(timer.tick(at: 1215, activity: .active) == .started)
}

@Test(arguments: [(119, 15 * 60), (120, 20 * 60)] as [(TimeInterval, Int)])
func timeAwayAsLongAsAShortBreakStartsAFreshWorkInterval(length: TimeInterval, secondsLeft: Int) {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    // The Mac sleeps with 15 minutes to go. `now` stands still through all but a second of it, so only the continuous
    // clock, which an earlier sleep put 1000 s ahead, can tell how long it was.
    timer.tick(at: 300, activity: .unavailable, continuousTime: 1300)
    timer.tick(at: 301, activity: .active, continuousTime: 1300 + length)
    #expect(timer.remainingSeconds == secondsLeft)
}

@Test func separateTimesAwayDontAddUpToAShortBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    // The screen is locked for 100 seconds of every 6 minutes. That's 5 minutes in all, but none of them is as long as
    // a short break, so the break comes after 20 minutes at the Mac.
    for start in [260, 620, 980] as [TimeInterval] {
        timer.tick(at: start, activity: .unavailable)
        timer.tick(at: start + 100, activity: .active)
    }
    #expect(timer.remainingSeconds == 7 * 60)
    #expect(timer.tick(at: 1499, activity: .active) == nil)
    #expect(timer.tick(at: 1500, activity: .active) == .started)
}

@Test func timeAwayThatCountsAsALongBreakShorterThanTheShortOneStartsAFreshWorkInterval() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, longBreakDuration: 10, shortBreaksBeforeLongBreak: 1,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 1)
    #expect(timer.breakKind == .long)
    // The 10 seconds away are the long break that was next, though a short one is longer.
    timer.tick(at: 31, activity: .unavailable)
    timer.tick(at: 41, activity: .active)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 60)
}

@Test(arguments: [ActivityState.meeting, .appInFront("Factorio"), .fullScreen("Safari"), .appOpen("Factorio")])
func aBreakHeldBeforeAShortAbsenceIsStillDueAfterIt(holding: ActivityState) {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: holding)
    timer.tick(at: 30, activity: .unavailable)
    #expect(timer.pauseReason == .unavailable)

    // The return's sample decides, as at any deadline: what held the break still does.
    #expect(timer.isBreakDue(at: 33))
    #expect(timer.tick(at: 33, activity: holding) == nil)
    #expect(timer.pauseReason != nil)
    #expect(timer.remainingSeconds == 0)

    // Once it's over by the return from another short absence, the break starts then.
    timer.tick(at: 40, activity: .unavailable)
    #expect(timer.tick(at: 43, activity: .active) == .started)
}

@Test func aShortAbsenceHoldsWhatsLeftOfTheGracePeriod() {
    var timer = gracePeriodAfterACall()
    // The screen locks 4 seconds into the grace period's 10, for 3 seconds.
    timer.tick(at: 34, activity: .unavailable)
    #expect(timer.remainingSeconds == 6)
    // A call on return holds the break again, as it would without the absence.
    var call = timer
    #expect(call.tick(at: 37, activity: .meeting) == nil)
    #expect(call.pauseReason == .meeting)
    // Without one, the grace period runs on to the break.
    #expect(timer.isBreakDue(at: 37))
    #expect(timer.tick(at: 37, activity: .active) == nil)
    #expect(timer.remainingSeconds == 6)
    #expect(timer.tick(at: 43, activity: .active) == .started)
}

@Test func aShortAbsenceThatBeginsJustAfterTheDeadlineLeavesTheBreakDue() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, meetingGracePeriod: 10, appGracePeriod: 2, now: 0)
    timer.tick(at: 19, activity: .appInFront("Factorio"))
    // The screen locks before the tick for the deadline, a moment earlier, so the game held the break until then.
    timer.tick(at: 20.05, activity: .unavailable)
    #expect(timer.pauseReason == .unavailable)
    #expect(timer.remainingSeconds == 0)
    // The game is gone on return, and the grace period after an app follows.
    #expect(timer.tick(at: 23, activity: .active) == nil)
    #expect(timer.remainingSeconds == 2)
    #expect(timer.tick(at: 25, activity: .active) == .started)
}

@Test func aShortAbsenceWhileRemindersArePausedLeavesThePausedCountdown() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 8, activity: .active)
    timer.setManuallyPaused(true, at: 8)
    timer.tick(at: 10, activity: .unavailable)
    timer.tick(at: 13, activity: .active)
    // The pause goes on until it's resumed, and the countdown then goes on from its 12 seconds.
    #expect(timer.pauseReason == .manual)
    #expect(timer.remainingSeconds == 12)
    timer.setManuallyPaused(false, at: 100)
    timer.tick(at: 101, activity: .active)
    #expect(timer.remainingSeconds == 11)
}

@Test func aTimedPauseThatEndsDuringAShortAbsenceLeavesTheCountdownWaitingForTheReturn() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 8, activity: .active)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 8)
    timer.tick(at: 10, activity: .unavailable)
    // The app wakes for the pause's end with the screen still locked, which holds the countdown now.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:00:00+01:00"), at: 12)
    timer.tick(at: 12, activity: .unavailable)
    #expect(timer.pauseReason == .unavailable)
    timer.tick(at: 14, activity: .active)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 12)
}

@Test(arguments: [true, false])
func theEndOfWorkingHoursDuringAShortAbsenceStartsTheCountdownOver(ticksAtTheEnd: Bool) {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 15, activity: .unavailable)
    #expect(timer.remainingSeconds == 5)
    // The app wakes as the hours end, unless the Mac sleeps through it. Then the return is the first tick after them.
    if ticksAtTheEnd { timer.tick(at: 16, activity: .unavailable, withinWorkingHours: false) }
    timer.tick(at: 18, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.remainingSeconds == 20)
}

@Test func aShortAbsenceAsWorkingHoursBeginLeavesTheFullWorkInterval() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 10, activity: .unavailable, withinWorkingHours: false)
    timer.tick(at: 12, activity: .unavailable)
    #expect(timer.pauseReason == .unavailable)
    timer.tick(at: 14, activity: .active)
    #expect(timer.remainingSeconds == 20)
}

@Test func theLengthsOnReturnDecideWhetherAShortAbsenceStartsAFreshWorkInterval() {
    var away = BreakTimer(workDuration: 60, breakDuration: 10, now: 0)
    away.tick(at: 30, activity: .unavailable)

    // A short break that grows from 10 seconds to 20 during 15 seconds away makes them too short for a rest.
    var longerBreak = away
    longerBreak.configure(workDuration: 60, breakDuration: 20, at: 35)
    longerBreak.tick(at: 45, activity: .active)
    #expect(longerBreak.remainingSeconds == 30)

    // One that shrinks to 5 seconds makes 5 seconds away enough.
    var shorterBreak = away
    shorterBreak.configure(workDuration: 60, breakDuration: 5, at: 32)
    shorterBreak.tick(at: 35, activity: .active)
    #expect(shorterBreak.remainingSeconds == 60)

    // Another work interval starts over at its new length, as at any time between breaks, and waits there.
    var longerWork = away
    longerWork.configure(workDuration: 90, breakDuration: 10, at: 32)
    longerWork.tick(at: 35, activity: .active)
    #expect(longerWork.remainingSeconds == 90)
}

@Test func outsideWorkingHoursTheCountdownWaitsAtTheFullWorkInterval() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 15, activity: .active)
    #expect(timer.remainingSeconds == 5)
    // At the deadline, the working hours of that tick decide whether the break would start, like they do for `tick`.
    #expect(timer.isBreakDue(at: 20, withinWorkingHours: true))
    #expect(!timer.isBreakDue(at: 20, withinWorkingHours: false))
    // The hours end with 5 seconds to go, which start over rather than run out.
    timer.tick(at: 16, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.remainingSeconds == 20)
    // Long after the old deadline, no break has come due.
    #expect(!timer.isBreakDue(at: 600, withinWorkingHours: false))
    #expect(timer.tick(at: 600, activity: .active, withinWorkingHours: false) == nil)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
    // Nothing needs to tick. The app wakes when the hours begin.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)
}

@Test func aFreshWorkIntervalStartsWhenWorkingHoursBegin() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 0, activity: .active, withinWorkingHours: false)
    timer.tick(at: 3600, activity: .active)
    // The hour outside them doesn't count toward the interval.
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 20)
    #expect(timeUntilNextTick(of: timer, countdown: .always) == 1)
    timer.tick(at: 3601, activity: .active)
    #expect(timer.remainingSeconds == 19)
    #expect(timer.tick(at: 3620, activity: .active) == .started)
}

@Test func aBreakRunningWhenWorkingHoursEndFinishesOnSchedule() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(timer.tick(at: 20, activity: .active) == .started)
    timer.tick(at: 22, activity: .active, withinWorkingHours: false)
    #expect(timer.phase == .resting)
    #expect(timer.remainingSeconds == 3)
    // It's a finish, unlike a break that time away ends, so its end sound can play.
    #expect(timer.tick(at: 25, activity: .active, withinWorkingHours: false) == .finished)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.remainingSeconds == 20)
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)
}

@Test(arguments: [ActivityState.meeting, .appInFront("Factorio"), .fullScreen("Safari"), .appOpen("Factorio")])
func aBreakThatAMeetingOrAnAppHoldsAsWorkingHoursEndIsDropped(holding: ActivityState) {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: holding)
    #expect(timer.pauseReason != nil)
    // The tick that wakes for the end of the hours starts the countdown over, with the call or the game still on.
    timer.tick(at: 30, activity: holding, withinWorkingHours: false)
    #expect(timer.remainingSeconds == 20)
    // The call ends, or the game leaves the front, after the hours do, and the held break doesn't start outside them.
    #expect(timer.tick(at: 40, activity: .active, withinWorkingHours: false) == nil)
    #expect(timer.phase == .working)
    #expect(timer.remainingSeconds == 20)
}

@Test func aBreakCanStillBeTakenOutsideWorkingHours() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 10, activity: .active, withinWorkingHours: false)
    // Only the breaks that come due are off, so the menu's break action still works.
    #expect(timer.canStartBreak)
    // The break is taken by hand while still outside working hours.
    timer.startBreak(at: 10, activity: .active, withinWorkingHours: false)
    #expect(timer.phase == .resting)
    #expect(timer.tick(at: 15, activity: .active, withinWorkingHours: false) == .finished)
    // Afterwards the countdown waits again.
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.remainingSeconds == 20)
}

@Test func pausingByHandLastsAcrossTheEndAndStartOfWorkingHours() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .active)
    timer.setManuallyPaused(true, at: 5)
    // The pause shows rather than the hours, as only resuming ends it.
    timer.tick(at: 100, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .manual)
    #expect(timer.remainingSeconds == 20)
    // The hours begin again. Reminders stay paused, with a fresh interval waiting.
    timer.tick(at: 200, activity: .active)
    #expect(timer.pauseReason == .manual)
    #expect(timer.remainingSeconds == 20)
    timer.setManuallyPaused(false, at: 300)
    timer.tick(at: 301, activity: .active)
    #expect(timer.remainingSeconds == 19)
}

@Test func aTimedPauseEndsWhenTheWallClockReachesItsEnd() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .active)
    // An hour's pause from 14:00.
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 5)
    // The wall clock decides, not the timer's own timestamps, which stand still while the Mac sleeps: they've
    // moved on 10 seconds when the clock reads 14:59:59. A sleep also reports time away, which resets the
    // interval and has its own test below.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T14:59:59+01:00"), at: 15)
    timer.tick(at: 15, activity: .active)
    #expect(timer.pauseReason == .manual)
    // Nothing needs to tick before the pause ends, a second later, which the app wakes for.
    #expect(timeUntilNextTick(of: timer, countdown: .always, at: moment("2026-11-30T14:59:59+01:00")) == 1)

    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:00:00+01:00"), at: 16)
    timer.tick(at: 16, activity: .active)
    #expect(timer.pauseReason == nil)
    // As after resuming by hand, the countdown goes on from the 15 seconds it was paused at.
    #expect(timer.remainingSeconds == 15)
    timer.tick(at: 17, activity: .active)
    #expect(timer.remainingSeconds == 14)
}

@Test func aTimedPauseFollowsTheWallClockWhenItIsSet() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 0)
    // Two hours of the timer's own timestamps go by, but the clock was set back and reads 14:30.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T14:30:00+01:00"), at: 7200)
    #expect(timer.pauseReason == .manual)
    // A second later the clock is set forward, past the end.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:10:00+01:00"), at: 7201)
    #expect(timer.pauseReason == nil)
}

@Test func aPauseUntilAMomentThatHasPassedEndsAtOnce() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .active)
    // The end, 14:00, has passed when the pause is set at 14:00:30, as when a launch restores a saved pause
    // that ended while bradipo wasn't running.
    timer.setManuallyPaused(true, until: moment("2026-11-30T14:00:00+01:00"), at: 5)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T14:00:30+01:00"), at: 5)
    #expect(timer.pauseReason == nil)
    // The countdown didn't lose its place.
    timer.tick(at: 6, activity: .active)
    #expect(timer.remainingSeconds == 14)
}

@Test func aTimedPauseThatEndedWhileTheMacSleptIsOverOnWake() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .active, continuousTime: 5)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 5)
    timer.tick(at: 6, activity: .unavailable, continuousTime: 6)
    // The Mac wakes at 15:30, an hour and a half after it went to sleep. The first tick finds the pause over, and the
    // time away resets the interval.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:30:00+01:00"), at: 8)
    timer.tick(at: 8, activity: .active, continuousTime: 5406)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 20)
}

@Test func resumingByHandEndsATimedPauseEarly() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 0)
    timer.setManuallyPaused(false, at: 10)
    #expect(timer.pauseReason == nil)
    #expect(timer.pauseEnd == nil)

    // A pause until resumed that follows isn't ended by the first one's end.
    timer.setManuallyPaused(true, at: 20)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:00:00+01:00"), at: 30)
    #expect(timer.pauseReason == .manual)
}

@Test func pausingAgainChangesWhenThePauseEnds() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .active)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 5)
    // At 14:30 the pause is put off to 16:00, so it outlasts its first end.
    timer.setManuallyPaused(true, until: moment("2026-11-30T16:00:00+01:00"), at: 10)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:00:00+01:00"), at: 20)
    #expect(timer.pauseReason == .manual)

    // Then it's changed to last until resumed, so 16:00 doesn't end it either.
    timer.setManuallyPaused(true, at: 30)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T16:00:00+01:00"), at: 40)
    #expect(timer.pauseReason == .manual)

    // And back to a timed one, which ends.
    timer.setManuallyPaused(true, until: moment("2026-11-30T17:00:00+01:00"), at: 50)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T17:00:00+01:00"), at: 60)
    // The countdown goes on from the 15 seconds it was first paused at.
    timer.tick(at: 61, activity: .active)
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 14)
}

@Test func choosingAPausesEndAgainStartsAtTheEndOfThePauseThatIsRunning() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // Paused at 18:47 for four hours. At 18:50, the next full hour is 19:00: a chooser that started there would cut
    // the pause short by almost four hours for someone who only meant to look, or to nudge the end.
    timer.setManuallyPaused(true, until: moment("2026-11-30T22:47:00+01:00"), at: 0)
    #expect(timer.suggestedPauseEnd(at: moment("2026-11-30T18:50:00+01:00"), in: rome)
        == moment("2026-11-30T22:47:00+01:00"))

    // A pause that ends before the next full hour keeps its end as well, rather than growing to 19:00.
    timer.setManuallyPaused(true, until: moment("2026-11-30T18:55:00+01:00"), at: 1)
    #expect(timer.suggestedPauseEnd(at: moment("2026-11-30T18:50:00+01:00"), in: rome)
        == moment("2026-11-30T18:55:00+01:00"))
}

@Test func choosingAPausesEndStartsAtTheNextFullHourWithoutAnEndToKeep() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // Reminders that aren't paused.
    #expect(timer.suggestedPauseEnd(at: moment("2026-11-30T18:50:00+01:00"), in: rome)
        == moment("2026-11-30T19:00:00+01:00"))

    // A pause until resumed has no end.
    timer.setManuallyPaused(true, at: 0)
    #expect(timer.suggestedPauseEnd(at: moment("2026-11-30T18:50:00+01:00"), in: rome)
        == moment("2026-11-30T19:00:00+01:00"))

    // The clock has reached the end of a timed pause, which the next tick resumes reminders for. The end isn't one
    // that can be chosen any more.
    timer.setManuallyPaused(true, until: moment("2026-11-30T18:50:00+01:00"), at: 1)
    #expect(timer.suggestedPauseEnd(at: moment("2026-11-30T18:50:00+01:00"), in: rome)
        == moment("2026-11-30T19:00:00+01:00"))
}

@Test func aPausesEndLeftAsTheChooserStartedKeepsItsSeconds() {
    // A link paused reminders until 23:47:30, which the chooser starts at and shows as 23:47. Confirming it as it is
    // keeps the pause as long as it was, rather than ending it half a minute early.
    let suggested = moment("2026-11-30T23:47:30+01:00")
    #expect(BreakTimer.pauseEnd(chosen: suggested, suggested: suggested, in: rome) == suggested)
}

@Test func aChangedPausesEndEndsAtTheStartOfItsMinute() {
    // Stepping the minute of 23:47:30 up keeps the seconds that the chooser doesn't show. The pause ends as the clock
    // shows 23:48, the time that was chosen, rather than at 23:48:30.
    #expect(BreakTimer.pauseEnd(chosen: moment("2026-11-30T23:48:30+01:00"),
                                suggested: moment("2026-11-30T23:47:30+01:00"), in: rome)
        == moment("2026-11-30T23:48:00+01:00"))
}

@Test func aPausesEndOnTheMinuteLeftAsTheChooserStartedStaysThere() {
    // The next full hour, which the chooser starts at for a new pause. Confirmed as it is, the pause ends then, not a
    // minute before or after.
    let suggested = moment("2026-11-30T19:00:00+01:00")
    #expect(BreakTimer.pauseEnd(chosen: suggested, suggested: suggested, in: rome) == suggested)
}

@Test func restartingTheTimerEndsATimedPause() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 5, activity: .active)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 5)
    timer.restart(at: 10)
    #expect(timer.pauseReason == nil)
    // The app wakes for an end and saves it for the next launch, so none is left behind.
    #expect(timer.pauseEnd == nil)
    #expect(timer.remainingSeconds == 20)
}

@Test func aTimedPauseThatEndsOutsideWorkingHoursLeavesTheCountdownWaiting() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 15, activity: .active)
    // Paused at 16:00 until 18:00, with working hours that end at 17:00.
    timer.setManuallyPaused(true, until: moment("2026-11-30T18:00:00+01:00"), at: 15)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T17:00:00+01:00"), at: 100)
    timer.tick(at: 100, activity: .active, withinWorkingHours: false)
    // The pause shows rather than the hours, as it does for one that lasts until resumed.
    #expect(timer.pauseReason == .manual)

    // From 18:00 it's the hours that hold the countdown, at its full length, and no break comes due.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T18:00:00+01:00"), at: 200)
    #expect(!timer.isBreakDue(at: 200, withinWorkingHours: false))
    timer.tick(at: 200, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.remainingSeconds == 20)
    #expect(timer.tick(at: 3800, activity: .active, withinWorkingHours: false) == nil)
}

@Test func aTimedPauseThatLastsTheNightEndsWithAFreshWorkInterval() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 15, activity: .active)
    // Paused on Monday at 16:00 until Tuesday at 10:00, with working hours from 9:00 to 17:00.
    timer.setManuallyPaused(true, until: moment("2026-12-01T10:00:00+01:00"), at: 15)
    timer.resumeIfPauseEnded(by: moment("2026-11-30T17:00:00+01:00"), at: 100)
    timer.tick(at: 100, activity: .active, withinWorkingHours: false)
    // The hours begin again an hour before the pause ends, which doesn't end it.
    timer.resumeIfPauseEnded(by: moment("2026-12-01T09:00:00+01:00"), at: 200)
    timer.tick(at: 200, activity: .active)
    #expect(timer.pauseReason == .manual)

    timer.resumeIfPauseEnded(by: moment("2026-12-01T10:00:00+01:00"), at: 300)
    timer.tick(at: 300, activity: .active)
    #expect(timer.pauseReason == nil)
    // The end of the hours reset the 5 seconds that were left on Monday.
    #expect(timer.remainingSeconds == 20)
    #expect(timer.tick(at: 320, activity: .active) == .started)
}

@Test func aBreakThatWasDueBeforeATimedPauseStartsAsThePauseEnds() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    // A meeting holds the due break, and then reminders are paused until 15:00.
    timer.tick(at: 20, activity: .meeting)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 21)
    #expect(!timer.isBreakDue(at: 30))

    // The pause ends before the app asks whether a break is due, so the tick that ends it reads the camera and
    // microphone and can start the break.
    timer.resumeIfPauseEnded(by: moment("2026-11-30T15:00:00+01:00"), at: 40)
    #expect(timer.isBreakDue(at: 40))
    #expect(timer.tick(at: 40, activity: .active) == .started)
}

@Test func aTimedPauseCannotStartDuringABreak() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The timer ignores a pause during a break, which is why `pause(until:at:)` snoozes one first. The ignored
    // pause leaves no end behind for the app to wake for or save.
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 2)
    #expect(timer.pauseEnd == nil)
    #expect(timer.tick(at: 5, activity: .active) == .finished)
    #expect(timer.pauseReason == nil)
}

@Test func voiceOverReadsTheTimeLeftInWords() {
    // German in Germany, where the units would otherwise read "4 Minuten und 47 Sekunden".
    let locale = Locale.interface(current: Locale(identifier: "de_DE"), localization: "en")
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 5 * 60, now: 0)
    timer.tick(at: 1, activity: .active)
    // The countdown in the menu bar shows 19:59, which read out could pass for a time of day.
    #expect(timer.spokenRemainingTime(locale: locale) == "19 minutes, 59 seconds remaining")
    timer.startBreak(at: 1, activity: .active)
    // A whole number of minutes leaves out the seconds.
    #expect(timer.spokenRemainingTime(locale: locale) == "5 minutes remaining")
    timer.tick(at: 14, activity: .active)
    #expect(timer.spokenRemainingTime(locale: locale) == "4 minutes, 47 seconds remaining")
    // The units follow the locale they're given, which is why the app passes the interface locale rather than the
    // person's own.
    #expect(timer.spokenRemainingTime(locale: Locale(identifier: "de_DE")) == "Noch 4 Minuten und 47 Sekunden")
    // Half a second left shows as 0:01, and it's one second, not "1 seconds".
    timer.tick(at: 300.5, activity: .active)
    #expect(timer.spokenRemainingTime(locale: locale) == "1 second remaining")
}

@Test func voiceOverReadsTheLongestLengthInMinutes() {
    // Lengths go up to 99:59, which the countdown shows in minutes and seconds. With hours, VoiceOver would read
    // "1 hour, 39 minutes, 59 seconds" for it.
    let timer = BreakTimer(workDuration: 99 * 60 + 59, breakDuration: 20, now: 0)
    #expect(timer.spokenRemainingTime(locale: Locale(identifier: "en_US")) == "99 minutes, 59 seconds remaining")
}

@Test func voiceOverReadsALengthInWords() {
    // VoiceOver names the banner's Snooze button and its actions for other lengths this way: "Snooze for 2 minutes".
    let locale = Locale(identifier: "en_US")
    #expect(BreakTimer.spoken(seconds: 120, locale: locale) == "2 minutes")
    #expect(BreakTimer.spoken(seconds: 20, locale: locale) == "20 seconds")
}

@Test func aSnoozedLongBreakComesBackAtItsFullLengthWithoutMovingTheCycle() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 1,
                           snoozeDuration: 5, now: 0)
    // The cycle's short break runs from 10 s to 12 s, so the break at 22 s is long.
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    #expect(timer.tick(at: 22, activity: .active) == .started)
    #expect(timer.breakKind == .long)

    timer.snoozeBreak(at: 23)
    #expect(timer.phase == .working)
    #expect(timer.isSnoozed)
    // Stopping the break instead would count it, and the next break would be the new cycle's short one.
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 5)
    // The app ticks after a snooze. The tick reports no finish, so no end sound plays.
    #expect(timer.tick(at: 23, activity: .active) == nil)

    #expect(timer.tick(at: 27.999, activity: .active) == nil)
    #expect(timer.phase == .working)
    // It comes back as a break that comes due does, so its start sound plays, and with its full 8 seconds rather
    // than the 7 that were left when it was snoozed.
    #expect(timer.tick(at: 28, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 8)
    #expect(!timer.isSnoozed)
    #expect(timer.tick(at: 36, activity: .active) == .finished)

    // The long break that came back starts the new cycle, so the next break is that cycle's short one.
    #expect(timer.tick(at: 46, activity: .active) == .started)
    #expect(timer.breakKind == .short)
}

@Test func aLongBreakTakenByHandAndSnoozedComesBackLong() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    #expect(timer.breakKind == .short)
    timer.startBreak(.long, at: 5, activity: .active)
    timer.snoozeBreak(at: 6)
    // A short break was next before the long one was taken, but it's the long break that was put off.
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 26, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
    // Once it runs, it starts a new cycle, as when it was first taken.
    #expect(timer.shortBreaksRemaining == 2)
}

@Test func aSnoozedLongBreakGivesWayToAShortBreakIfTheTargetWasRaisedDuringTheBreak() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 3,
                           snoozeDuration: 5, now: 0)
    // The cycle's three short breaks start at 10 s, 22 s and 34 s, so the break at 46 s is long.
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    #expect(timer.tick(at: 22, activity: .active) == .started)
    #expect(timer.tick(at: 24, activity: .active) == .finished)
    #expect(timer.tick(at: 34, activity: .active) == .started)
    #expect(timer.tick(at: 36, activity: .active) == .finished)
    #expect(timer.tick(at: 46, activity: .active) == .started)
    #expect(timer.breakKind == .long)

    timer.configure(workDuration: 10, breakDuration: 2, shortBreaksBeforeLongBreak: 4, at: 47)
    // The long break started a new cycle, so the menu counts all of that cycle's short breaks, at the new target.
    #expect(timer.shortBreaksRemaining == 4)
    timer.snoozeBreak(at: 48)
    // The snooze puts back the three short breaks of the cycle the long break ended. Four now come before a long
    // break, so one more is next, as when the target is raised during the snooze instead.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    #expect(timer.tick(at: 53, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 2)
    #expect(timer.tick(at: 55, activity: .active) == .finished)
    #expect(timer.tick(at: 65, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aSnoozedLongBreakGivesWayToAShortBreakIfTheTargetIsRaisedDuringTheSnooze() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 3,
                           snoozeDuration: 5, now: 0)
    // The cycle's three short breaks start at 10 s, 22 s and 34 s, so the break at 46 s is long.
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    #expect(timer.tick(at: 22, activity: .active) == .started)
    #expect(timer.tick(at: 24, activity: .active) == .finished)
    #expect(timer.tick(at: 34, activity: .active) == .started)
    #expect(timer.tick(at: 36, activity: .active) == .finished)
    #expect(timer.tick(at: 46, activity: .active) == .started)
    #expect(timer.breakKind == .long)

    timer.snoozeBreak(at: 47)
    #expect(timer.breakKind == .long)
    timer.configure(workDuration: 10, breakDuration: 2, shortBreaksBeforeLongBreak: 4, at: 48)
    // The snooze put back the three short breaks of the cycle the long break ended. Four now come before a long
    // break, so one more is next, as when the target is raised during the break instead.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    #expect(timer.tick(at: 52, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 2)
    #expect(timer.tick(at: 54, activity: .active) == .finished)
    #expect(timer.tick(at: 64, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aLongBreakTakenByHandAndSnoozedGivesWayToAShortBreakIfTheTargetWasRaisedDuringTheBreak() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 3,
                           snoozeDuration: 5, now: 0)
    // One of the cycle's three short breaks runs, and then the long break is taken while a short one is next.
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    timer.startBreak(.long, at: 13, activity: .active)
    #expect(timer.breakKind == .long)

    timer.configure(workDuration: 10, breakDuration: 2, shortBreaksBeforeLongBreak: 4, at: 14)
    timer.snoozeBreak(at: 15)
    // Taken early, the long break still ended a cycle of three short breaks, so it's one more short break that the
    // raised target puts before it, not the three still to come in a cycle with one taken. That's what raising the
    // target during the snooze gives too.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    #expect(timer.tick(at: 20, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.tick(at: 22, activity: .active) == .finished)
    #expect(timer.tick(at: 32, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aLongBreakTakenByHandAndSnoozedGivesWayToAShortBreakIfTheTargetIsRaisedDuringTheSnooze() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 3,
                           snoozeDuration: 5, now: 0)
    // One of the cycle's three short breaks runs, and then the long break is taken while a short one is next.
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    timer.startBreak(.long, at: 13, activity: .active)

    timer.snoozeBreak(at: 14)
    // A snoozed long break stays next even when it was taken early, so all three short breaks of its cycle count.
    #expect(timer.breakKind == .long)
    timer.configure(workDuration: 10, breakDuration: 2, shortBreaksBeforeLongBreak: 4, at: 15)
    // So the raised target puts one more short break before it, as when it's raised during the break instead.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    #expect(timer.tick(at: 19, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.tick(at: 21, activity: .active) == .finished)
    #expect(timer.tick(at: 31, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aSnoozedLongBreakKeepsTheShortBreaksItsCycleHadPastALoweredTarget() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 3,
                           snoozeDuration: 5, now: 0)
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    #expect(timer.tick(at: 22, activity: .active) == .started)
    #expect(timer.tick(at: 24, activity: .active) == .finished)
    // Two short breaks have run, so lowering the target to one makes the long break next.
    timer.configure(workDuration: 10, breakDuration: 2, shortBreaksBeforeLongBreak: 1, at: 25)
    #expect(timer.tick(at: 34, activity: .active) == .started)
    #expect(timer.breakKind == .long)

    timer.snoozeBreak(at: 35)
    #expect(timer.breakKind == .long)
    timer.configure(workDuration: 10, breakDuration: 2, shortBreaksBeforeLongBreak: 2, at: 36)
    // The snooze put back both short breaks of the cycle, not the one that the target asked for as the long break
    // started, so raising the target to two during the snooze still has the long break next, as raising it during
    // the break does.
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 40, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aSnoozedShortBreakLeavesTheShortBreaksAlreadyTakenCounted() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    // The cycle's first short break runs in full, so it counts.
    #expect(timer.tick(at: 60, activity: .active) == .started)
    #expect(timer.tick(at: 70, activity: .active) == .finished)
    // The second is snoozed. Only its own count is undone, so it's still the one short break left.
    #expect(timer.tick(at: 130, activity: .active) == .started)
    timer.snoozeBreak(at: 131)
    #expect(timer.shortBreaksRemaining == 1)

    #expect(timer.tick(at: 151, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.tick(at: 161, activity: .active) == .finished)
    // Both short breaks of the cycle have now run, so the long break is next. Had the snooze forgotten the first
    // one, a third short break would come instead.
    #expect(timer.tick(at: 221, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aSnoozedShortBreakIsNotCounted() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(timer.shortBreaksRemaining == 1)
    timer.snoozeBreak(at: 1)
    // Both short breaks of the cycle are still to come, the snoozed one first.
    #expect(timer.shortBreaksRemaining == 2)
    #expect(timer.breakKind == .short)

    #expect(timer.tick(at: 21, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 31, activity: .active) == .finished)
    // If the snoozed break had counted as well as the one that came back, this would be the long break.
    #expect(timer.tick(at: 91, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.tick(at: 101, activity: .active) == .finished)
    #expect(timer.breakKind == .long)
}

@Test func snoozingAgainAndAgainDoesNotMoveTheCycle() {
    var timer = BreakTimer(workDuration: 30, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 1,
                           snoozeDuration: 5, now: 0)
    // The short break comes back each time it's snoozed, and nothing limits how often.
    #expect(timer.tick(at: 30, activity: .active) == .started)
    timer.snoozeBreak(at: 31)
    #expect(timer.tick(at: 36, activity: .active) == .started)
    timer.snoozeBreak(at: 36)
    #expect(timer.tick(at: 41, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.tick(at: 43, activity: .active) == .finished)

    // Counted once, it leaves the long break next, which comes back as often too.
    #expect(timer.tick(at: 73, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    timer.snoozeBreak(at: 74)
    #expect(timer.tick(at: 79, activity: .active) == .started)
    timer.snoozeBreak(at: 80)
    #expect(timer.tick(at: 85, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 93, activity: .active) == .finished)

    // Then the cycle starts over with its one short break.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func onlyABreakCanBeSnoozed() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    // Between breaks there's no break to snooze.
    #expect(!timer.canSnooze)
    timer.snoozeBreak(at: 5)
    #expect(!timer.isSnoozed)
    timer.tick(at: 5, activity: .active)
    #expect(timer.remainingSeconds == 55)

    timer.startBreak(at: 5, activity: .active)
    #expect(timer.canSnooze)
    timer.snoozeBreak(at: 6)
    timer.tick(at: 16, activity: .active)
    #expect(timer.remainingSeconds == 10)
    // Nor is a snooze a break, so snoozing again doesn't put the break off further.
    #expect(!timer.canSnooze)
    timer.snoozeBreak(at: 16)
    timer.tick(at: 17, activity: .active)
    #expect(timer.remainingSeconds == 9)
}

@Test func aSnoozeLastsNoLongerThanTheWorkInterval() {
    var timer = BreakTimer(workDuration: 300, breakDuration: 10, snoozeDuration: 600, now: 0)
    // The menu says when the break comes back from this.
    #expect(timer.snoozeLength == 300)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    // A 10-minute snooze would read 10:00, a character wider than the countdown of a 5-minute work interval.
    #expect(timer.formattedRemainingTime == "5:00")
    #expect(timer.tick(at: 300.999, activity: .active) == nil)
    #expect(timer.tick(at: 301, activity: .active) == .started)
}

@Test func lengtheningTheWorkIntervalBringsBackTheSnoozeLengthSet() {
    var timer = BreakTimer(workDuration: 1200, breakDuration: 10, snoozeDuration: 600, now: 0)
    timer.configure(workDuration: 300, breakDuration: 10, at: 1)
    // A 5-minute work interval holds a snooze to 5 minutes, but the 10 set stay set.
    #expect(timer.snoozeLength == 300)
    #expect(timer.snoozeDuration == 600)
    // So a long enough work interval lets a snooze last them all again, without setting them anew.
    timer.configure(workDuration: 1200, breakDuration: 10, at: 2)
    #expect(timer.snoozeLength == 600)
}

@Test func theCountdownKeepsTheWidthOfTheWorkIntervalDuringASnooze() {
    var timer = BreakTimer(workDuration: 600, breakDuration: 20, snoozeDuration: 20, now: 0)
    #expect(timer.formattedRemainingTime == "10:00")
    timer.startBreak(at: 0, activity: .active)
    #expect(timer.formattedRemainingTime == "0:20")
    // The snooze is the work countdown, so it keeps the width of a 10-minute interval, as that countdown does
    // when it nears zero.
    timer.snoozeBreak(at: 0)
    #expect(timer.formattedRemainingTime == "00:20")
}

/// A timer with a minute's work between breaks and two 10-second short breaks before each 90-second long one. The
/// long break is taken by hand at 0 s and snoozed at 1 s for 20 seconds.
private func snoozedLongBreak() -> BreakTimer {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    return timer
}

@Test func anAbsenceShorterThanASnoozedLongBreakStartsAFullWorkIntervalWithItNext() {
    var timer = snoozedLongBreak()
    // The screen is locked from 5 s until 94 s, a second short of the long break's 90 seconds, so it doesn't count as
    // the long break. It's longer than a short break, so it ends the snooze.
    timer.tick(at: 5, activity: .unavailable)
    timer.tick(at: 94, activity: .active)
    #expect(!timer.isSnoozed)
    // A full work interval of a minute starts on return, so it comes due at 154 s.
    #expect(timer.remainingSeconds == 60)
    // The break that was snoozed still hasn't been taken.
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 153, activity: .active) == nil)
    #expect(timer.tick(at: 154, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
}

@Test func anAbsenceShorterThanAShortBreakDuringASnoozeLeavesTheSnoozeRunning() {
    var timer = snoozedLongBreak()
    // The snooze started at 1 s, so 16 of its 20 seconds are left as the screen locks, for 5 seconds.
    timer.tick(at: 5, activity: .unavailable)
    #expect(timer.pauseReason == .unavailable)
    timer.tick(at: 10, activity: .active)
    #expect(timer.isSnoozed)
    #expect(timer.remainingSeconds == 16)
    // The snoozed long break comes back once they've run out.
    #expect(timer.tick(at: 25, activity: .active) == nil)
    #expect(timer.tick(at: 26, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aLongAbsenceDuringASnoozedLongBreakCountsAsTheLongBreak() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active, continuousTime: 0)
    // Snoozing makes the long break next again, so time away now can count as it, as it can before any long break.
    timer.snoozeBreak(at: 1)
    #expect(timer.isSnoozed)
    #expect(timer.breakKind == .long)

    // Off to lunch at 5 s, with the lid closed for an hour, which only the continuous clock counts.
    timer.tick(at: 5, activity: .unavailable, continuousTime: 5)
    #expect(timer.tick(at: 6, activity: .active, continuousTime: 3605) == nil)
    // The hour counts as the long break, so a new cycle starts with both of its short breaks to come.
    #expect(!timer.isSnoozed)
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 2)
    // The work interval starts over, and the break at its end is short.
    #expect(timer.remainingSeconds == 60)
    #expect(timer.tick(at: 66, activity: .active, continuousTime: 3665) == .started)
    #expect(timer.breakKind == .short)
}

@Test func aLongAbsenceDuringASnoozedShortBreakKeepsTheShortBreakNext() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    // The cycle's first short break runs its full length.
    #expect(timer.tick(at: 60, activity: .active) == .started)
    #expect(timer.tick(at: 70, activity: .active) == .finished)
    // The second, the cycle's last, is snoozed, so it's next again rather than the long break.
    #expect(timer.tick(at: 130, activity: .active) == .started)
    timer.snoozeBreak(at: 131)
    #expect(timer.isSnoozed)
    #expect(timer.breakKind == .short)

    // An hour away is longer than the long break, but only time away with the long break next counts as it. The
    // snoozed short break keeps its place, as time away of any length does with a short break next.
    timer.tick(at: 135, activity: .unavailable)
    timer.tick(at: 3735, activity: .active)
    #expect(!timer.isSnoozed)
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
    // After a full work interval, the snoozed short break comes at its full length, and then the long break is next.
    #expect(timer.tick(at: 3794, activity: .active) == nil)
    #expect(timer.tick(at: 3795, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 10)
    #expect(timer.tick(at: 3805, activity: .active) == .finished)
    #expect(timer.breakKind == .long)
}

@Test func theEndOfWorkingHoursDuringASnoozeStartsAFullWorkIntervalWithTheSnoozedBreakNext() {
    var timer = snoozedLongBreak()
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    #expect(!timer.isSnoozed)
    #expect(timer.pauseReason == .outsideWorkingHours)
    // The work interval starts over in full, a minute.
    #expect(timer.remainingSeconds == 60)
    // The snooze would have run out at 21 s, but no break comes due outside working hours.
    #expect(timer.tick(at: 30, activity: .active, withinWorkingHours: false) == nil)

    timer.tick(at: 1000, activity: .active)
    #expect(timer.remainingSeconds == 60)
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 1060, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aMeetingHoldsASnoozedBreakThatComesDue() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    #expect(timer.tick(at: 21, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    #expect(timer.remainingSeconds == 0)
    // As with any break a meeting holds, the next tick reads the camera and microphone and can start it.
    #expect(timer.isBreakDue(at: 30))
    #expect(timer.tick(at: 30, activity: .active) == .started)
    #expect(timer.remainingSeconds == 10)
}

@Test func anAppInFrontHoldsASnoozedBreakThatComesDue() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The game comes to the front during the break, which can still be snoozed, as it can during a call.
    timer.tick(at: 1, activity: .appInFront("Factorio"))
    #expect(timer.canSnooze)
    timer.snoozeBreak(at: 1)
    // The snooze counts down with the game in front, as a work interval does.
    timer.tick(at: 11, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == nil)
    #expect(timer.remainingSeconds == 10)
    // The game holds the break that the snooze ends in.
    #expect(timer.tick(at: 21, activity: .appInFront("Factorio")) == nil)
    #expect(timer.pauseReason == .appInFront("Factorio"))
    #expect(timer.remainingSeconds == 0)
    // As with any break the game holds, a tick that finds another app in front can start it.
    #expect(timer.isBreakDue(at: 30))
    #expect(timer.tick(at: 30, activity: .active) == .started)
    #expect(timer.remainingSeconds == 10)
}

@Test func pausingRemindersHoldsASnooze() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    timer.tick(at: 6, activity: .active)
    timer.setManuallyPaused(true, at: 6)
    timer.tick(at: 100, activity: .active)
    #expect(timer.pauseReason == .manual)
    #expect(timer.isSnoozed)
    #expect(timer.remainingSeconds == 15)

    // Resuming goes on with the 15 seconds that were left.
    timer.setManuallyPaused(false, at: 100)
    #expect(timer.tick(at: 114.999, activity: .active) == nil)
    #expect(timer.tick(at: 115, activity: .active) == .started)
}

@Test func pausingDuringABreakSnoozesItAndItComesBackOnceRemindersResume() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // As a `pause` link asks during a break. The timer holds no pause during one, so the break is snoozed first.
    timer.pause(until: nil, at: 1)
    #expect(timer.phase == .working)
    #expect(timer.isSnoozed)
    #expect(timer.pauseReason == .manual)
    // Like any snooze, it takes the break off the count, so both short breaks of the cycle are still to come.
    #expect(timer.shortBreaksRemaining == 2)

    // The pause holds the snooze for as long as it lasts.
    #expect(timer.tick(at: 3600, activity: .active) == nil)
    #expect(timer.remainingSeconds == 20)
    // Once reminders resume, the snoozed break comes when the rest of the snooze has gone by, and only then counts.
    timer.setManuallyPaused(false, at: 3600)
    #expect(timer.tick(at: 3619.999, activity: .active) == nil)
    #expect(timer.tick(at: 3620, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func aLongBreakPausedDuringItComesBackLongWithoutMovingTheCycle() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 1,
                           snoozeDuration: 20, now: 0)
    // The cycle's one short break runs in full, so the break after it is long.
    #expect(timer.tick(at: 60, activity: .active) == .started)
    #expect(timer.tick(at: 70, activity: .active) == .finished)
    #expect(timer.tick(at: 130, activity: .active) == .started)
    #expect(timer.breakKind == .long)

    timer.pause(until: nil, at: 131)
    // Starting the long break began a new cycle, which the snooze undoes, so the long break is still next.
    #expect(timer.breakKind == .long)
    timer.setManuallyPaused(false, at: 500)
    #expect(timer.tick(at: 520, activity: .active) == .started)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
}

@Test func aTimedPauseDuringABreakEndsWithTheSnoozedBreakStillToCome() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // As `pause?minutes=30` asks, at 14:30 on the wall clock.
    let end = moment("2026-11-30T15:00:00+01:00")
    timer.pause(until: end, at: 1)
    #expect(timer.pauseEnd == end)
    #expect(timer.isSnoozed)

    // The pause ends on its own, and the snoozed break comes 20 seconds later rather than a full work interval.
    timer.resumeIfPauseEnded(by: end, at: 1801)
    #expect(timer.pauseReason == nil)
    #expect(timer.tick(at: 1820.999, activity: .active) == nil)
    #expect(timer.tick(at: 1821, activity: .active) == .started)
}

@Test func pausingDuringABreakOutsideWorkingHoursLeavesTheWorkCountdownWaiting() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // Working hours end during the break, so a snooze has no length.
    timer.tick(at: 2, activity: .active, withinWorkingHours: false)
    timer.pause(until: nil, at: 3)
    // The break still ends and reminders pause, with the work countdown at its full length, as for any snooze then.
    #expect(timer.phase == .working)
    #expect(timer.pauseReason == .manual)
    #expect(!timer.isSnoozed)
    #expect(timer.remainingSeconds == 60)
}

@Test func aPauseOnceTheBreakHasRunOutLeavesItForTheTickAndPausesNothing() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The break has run out by the time the link arrives, so the timer turns the snooze down, and with it the pause,
    // which the timer can't hold during the break.
    timer.pause(until: nil, at: 10)
    #expect(timer.phase == .resting)
    #expect(!timer.isManuallyPaused)
    // The tick finishes the break in full, which the app lets it do before it pauses again, and nothing is snoozed.
    #expect(timer.tick(at: 10, activity: .active) == .finished)
    timer.pause(until: nil, at: 10)
    #expect(timer.pauseReason == .manual)
    #expect(!timer.isSnoozed)
}

@Test func pausingBetweenBreaksSnoozesNothing() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.tick(at: 5, activity: .active)
    timer.pause(until: nil, at: 5)
    // The countdown stops where it was, rather than at the snooze length.
    #expect(timer.pauseReason == .manual)
    #expect(!timer.isSnoozed)
    #expect(timer.remainingSeconds == 55)
}

@Test func takingABreakDuringASnoozeBringsTheSnoozedBreakBackNow() {
    var timer = snoozedLongBreak()
    // The menu's Take a Break starts whichever break is next, which is the long one that was snoozed, with all of its
    // 90 seconds.
    timer.startBreak(at: 5, activity: .active)
    #expect(timer.phase == .resting)
    #expect(timer.breakKind == .long)
    #expect(timer.remainingSeconds == 90)
    #expect(!timer.isSnoozed)
}

@Test func restartingTheTimerDuringASnoozeEndsItWithTheSnoozedBreakNext() {
    var timer = snoozedLongBreak()
    // A fresh work interval of a minute starts, with the snoozed break at its end.
    timer.restart(at: 5)
    #expect(!timer.isSnoozed)
    #expect(timer.remainingSeconds == 60)
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 65, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func changingTheWorkIntervalDuringASnoozeEndsItWithTheSnoozedBreakNext() {
    var timer = snoozedLongBreak()
    // Other settings leave the snooze running. It started at 1 s and lasts 20 seconds, so 19 are left at 2 s.
    timer.configure(workDuration: 60, breakDuration: 30, at: 2)
    timer.tick(at: 2, activity: .active)
    #expect(timer.isSnoozed)
    #expect(timer.remainingSeconds == 19)

    // A new work interval starts in full, as it does without a snooze.
    timer.configure(workDuration: 120, breakDuration: 30, at: 3)
    #expect(!timer.isSnoozed)
    #expect(timer.remainingSeconds == 120)
    #expect(timer.breakKind == .long)
    #expect(timer.tick(at: 123, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aNewSnoozeLengthIsForTheNextSnooze() {
    var timer = BreakTimer(workDuration: 600, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    timer.configure(workDuration: 600, breakDuration: 10, snoozeDuration: 60, at: 2)
    // The snooze that's running keeps its 20 seconds, as a break keeps its length.
    #expect(timer.tick(at: 20.999, activity: .active) == nil)
    #expect(timer.tick(at: 21, activity: .active) == .started)

    timer.snoozeBreak(at: 22)
    #expect(timer.remainingSeconds == 60)
    #expect(timer.tick(at: 81.999, activity: .active) == nil)
    #expect(timer.tick(at: 82, activity: .active) == .started)
}

@Test func aLongBreakSnoozedAfterLongBreaksAreTurnedOffComesBackShort() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    // The long break goes on after long breaks are turned off, but every break after it is short.
    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: false, at: 1)
    #expect(timer.breakKind == .long)
    timer.snoozeBreak(at: 2)
    #expect(timer.breakKind == .short)
    #expect(timer.tick(at: 22, activity: .active) == .started)
    #expect(timer.breakKind == .short)
    #expect(timer.remainingSeconds == 10)
}

@Test func aLongBreakSnoozedAfterLongBreaksAreTurnedOffAndOnAgainGivesWayToANewCycle() {
    var timer = BreakTimer(workDuration: 10, breakDuration: 2, longBreakDuration: 8, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 5, now: 0)
    // The cycle's two short breaks start at 10 s and 22 s, so the break at 34 s is long.
    #expect(timer.tick(at: 10, activity: .active) == .started)
    #expect(timer.tick(at: 12, activity: .active) == .finished)
    #expect(timer.tick(at: 22, activity: .active) == .started)
    #expect(timer.tick(at: 24, activity: .active) == .finished)
    #expect(timer.tick(at: 34, activity: .active) == .started)
    #expect(timer.breakKind == .long)

    timer.configure(workDuration: 10, breakDuration: 2, longBreaksEnabled: false, at: 35)
    timer.configure(workDuration: 10, breakDuration: 2, longBreaksEnabled: true, at: 36)
    // The long break runs on, so it's a long break that's snoozed.
    #expect(timer.breakKind == .long)
    timer.snoozeBreak(at: 37)
    // Turning long breaks on again started a new cycle, so the snooze doesn't put back the one the long break ended:
    // both of the new cycle's short breaks are still to come, as when they're turned off and on during the snooze
    // instead.
    #expect(timer.breakKind == .short)
    #expect(timer.shortBreaksRemaining == 2)
    #expect(timer.tick(at: 42, activity: .active) == .started)
    #expect(timer.breakKind == .short)
}

@Test func snoozingAShortBreakThatLongBreaksWereTurnedOnDuringAddsNoShortBreak() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           longBreaksEnabled: false, snoozeDuration: 20, now: 0)
    // While long breaks are off, the short break isn't counted as it starts.
    timer.startBreak(at: 0, activity: .active)
    // Turning them on during the break starts a new cycle that doesn't count it either.
    timer.configure(workDuration: 60, breakDuration: 10, longBreaksEnabled: true, at: 1)
    #expect(timer.shortBreaksRemaining == 2)
    // Snoozing has no count of the break's to undo. Taking one away anyway would put three short breaks before the
    // long one.
    timer.snoozeBreak(at: 2)
    #expect(timer.shortBreaksRemaining == 2)
}

@Test func aBreakSnoozedOutsideWorkingHoursWaitsForThemToBegin() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(timer.snoozeLength == 20)
    // Working hours end during the break, which runs on.
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    #expect(timer.phase == .resting)
    #expect(timer.canSnooze)
    // No break comes 20 seconds after a snooze now, so the menu mustn't say it does.
    #expect(timer.snoozeLength == nil)

    timer.snoozeBreak(at: 6)
    // No snooze starts, and the work countdown is at its full length, without a tick to find the hours over. The hours
    // could begin between the last tick and the click, and the break would then come 20 seconds after it rather than
    // the full work interval the menu promised.
    #expect(timer.phase == .working)
    #expect(!timer.isSnoozed)
    #expect(timer.remainingSeconds == 60)
    timer.tick(at: 6, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timer.tick(at: 26, activity: .active, withinWorkingHours: false) == nil)

    // The snoozed kind of break comes a full work interval after the hours begin.
    timer.tick(at: 1000, activity: .active)
    #expect(timer.snoozeLength == 20)
    #expect(timer.tick(at: 1059, activity: .active) == nil)
    #expect(timer.tick(at: 1060, activity: .active) == .started)
    #expect(timer.breakKind == .long)
}

@Test func aBreakIsDueWhenASnoozeRunsOut() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    // The app reads the camera and microphone for this tick, so a meeting can hold the break that comes back.
    #expect(!timer.isBreakDue(at: 20.5))
    #expect(timer.isBreakDue(at: 21))
}

@Test func snoozingABreakThatHasRunOutLeavesItToFinish() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 90, shortBreaksBeforeLongBreak: 2,
                           snoozeDuration: 20, now: 0)
    #expect(timer.tick(at: 60, activity: .active) == .started)
    // The click lands just after the break ran out at 70 s, before the tick that would have ended it.
    timer.snoozeBreak(at: 70.2)
    #expect(timer.phase == .resting)
    #expect(!timer.isSnoozed)
    // The tick that follows finishes it, so its end sound plays and it counts toward the cycle.
    #expect(timer.tick(at: 70.2, activity: .active) == .finished)
    #expect(timer.remainingSeconds == 60)
    #expect(timer.shortBreaksRemaining == 1)
}

@Test func aBreakCanBeSnoozedForALengthChosenThatOnce() {
    var timer = BreakTimer(workDuration: 600, breakDuration: 10, snoozeDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The banner's menu asks for 20 seconds rather than the 2 minutes set.
    timer.snoozeBreak(for: 20, at: 1)
    #expect(timer.isSnoozed)
    #expect(timer.remainingSeconds == 20)
    #expect(timer.tick(at: 20.999, activity: .active) == nil)
    #expect(timer.tick(at: 21, activity: .active) == .started)

    // The length set is still the one for a snooze that names none.
    timer.snoozeBreak(at: 22)
    #expect(timer.remainingSeconds == 120)
}

@Test func aSnoozeOfAChosenLengthLastsNoLongerThanTheWorkIntervalEither() {
    var timer = BreakTimer(workDuration: 300, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(for: 600, at: 1)
    // As for the length set, 10:00 would be a character wider than the countdown of a 5-minute work interval.
    #expect(timer.formattedRemainingTime == "5:00")
    // Stopping the break would show 5:00 as well, but this is a snooze: the short break comes back, uncounted.
    #expect(timer.isSnoozed)
    #expect(timer.shortBreaksRemaining == BreakTimer.defaultShortBreaksBeforeLongBreak)
    #expect(timer.tick(at: 300.999, activity: .active) == nil)
    #expect(timer.tick(at: 301, activity: .active) == .started)
    #expect(timer.breakKind == .short)
}

@Test func aBreakSnoozedForAChosenLengthOutsideWorkingHoursWaitsForThemToBegin() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    // Neither the banner nor the menu offers lengths now, but a click on one can land just after the hours end.
    timer.snoozeBreak(for: 30, at: 6)
    #expect(timer.phase == .working)
    #expect(!timer.isSnoozed)
    #expect(timer.remainingSeconds == 60)
    // The full cycle is still ahead because the snoozed break gets its turn again.
    #expect(timer.shortBreaksRemaining == BreakTimer.defaultShortBreaksBeforeLongBreak)
}

@Test func aBreakThatEndedCannotBeSnoozedForALengthChosenBefore() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, snoozeDuration: 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 10, activity: .active)
    // The menu's list of lengths can stay open as the break runs its full length.
    timer.snoozeBreak(for: 20, at: 11)
    #expect(!timer.isSnoozed)
    // The work interval that the break's end started goes on, rather than one of 20 seconds.
    timer.tick(at: 11, activity: .active)
    #expect(timer.remainingSeconds == 59)
}

@Test func theBannerOffersThePresetSnoozeLengths() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(timer.snoozeChoices == [20, 60, 120, 300, 600])
    // The banner's own snooze button snoozes for the 2 minutes set, so the list beside it has the other presets.
    #expect(timer.otherSnoozeLengths == [20, 60, 300, 600])
}

@Test func aSnoozeLengthThatIsNoPresetIsOfferedBesideThem() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 90, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The banner's own snooze button uses the length set, so a break can be snoozed for it as for a preset.
    #expect(timer.snoozeChoices == [20, 60, 90, 120, 300, 600])
    // The button already offers it, so the list beside the button has only the presets, all of which fit.
    #expect(timer.otherSnoozeLengths == [20, 60, 120, 300, 600])
}

@Test func presetsLongerThanTheWorkIntervalAreNotOffered() {
    var timer = BreakTimer(workDuration: 7 * 60, breakDuration: 20, snoozeDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // A snooze of 10 minutes would last the 7 of the work interval. Listing it as 7 min would offer a length that's
    // neither a preset nor the one set.
    #expect(timer.snoozeChoices == [20, 60, 120, 300])
    // The list beside the snooze button leaves out the 2 minutes set too, which the button snoozes for.
    #expect(timer.otherSnoozeLengths == [20, 60, 300])
}

@Test func aSnoozeLengthSetLongerThanTheWorkIntervalIsOfferedAsLongAsItLasts() {
    var timer = BreakTimer(workDuration: 7 * 60, breakDuration: 20, snoozeDuration: 10 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The snooze button says 7 min then, so that's the length a break can be snoozed for besides the presets that fit.
    #expect(timer.snoozeLength == 420)
    #expect(timer.snoozeChoices == [20, 60, 120, 300, 420])
    // The list beside the button leaves out those 7 minutes, which the button snoozes for, rather than the 10 set.
    #expect(timer.otherSnoozeLengths == [20, 60, 120, 300])
}

@Test func aSnoozeLengthThatLastsAsLongAsAPresetIsOfferedOnce() {
    var timer = BreakTimer(workDuration: 5 * 60, breakDuration: 20, snoozeDuration: 10 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The 10 minutes set last the 5 of the work interval, which is a preset too.
    #expect(timer.snoozeChoices == [20, 60, 120, 300])
    // The snooze button offers those 5 minutes, so the list beside it leaves out the preset of 5 minutes.
    #expect(timer.otherSnoozeLengths == [20, 60, 120])
}

@Test func outsideWorkingHoursNoSnoozeLengthIsOffered() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    // A snoozed break waits for working hours then, however long it's snoozed for.
    #expect(timer.snoozeChoices == [])
    #expect(!timer.hasSnoozeChoice)
}

@Test func thereIsAChoiceOfSnoozeLengthsOnlyWithOneBesidesTheSnoozeButtonsOwn() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(timer.hasSnoozeChoice)

    // A work interval of a minute holds the 2 minutes set to a minute, which the snooze button snoozes for. The preset
    // of 20 seconds is the one other length then, which is enough for the arrow to show.
    timer.configure(workDuration: 60, breakDuration: 20, at: 1)
    #expect(timer.otherSnoozeLengths == [20])
    #expect(timer.hasSnoozeChoice)

    // A work interval of 20 seconds holds the 2 minutes set to 20 seconds, and fits no longer preset. The banner's
    // snooze button already snoozes for those 20 seconds, so its arrow would have nothing else to offer.
    timer.configure(workDuration: 20, breakDuration: 20, at: 2)
    #expect(timer.snoozeChoices == [20])
    #expect(timer.otherSnoozeLengths == [])
    #expect(!timer.hasSnoozeChoice)
}

@Test func aBreakDrainsFromFull() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    // Between breaks there's no break to have drained.
    #expect(timer.fractionOfBreakLeft(at: 0) == 1)
    timer.tick(at: 30, activity: .active)
    #expect(timer.fractionOfBreakLeft(at: 30) == 1)

    timer.startBreak(at: 30, activity: .active)
    #expect(timer.fractionOfBreakLeft(at: 30) == 1)
    timer.tick(at: 35, activity: .active)
    #expect(timer.fractionOfBreakLeft(at: 35) == 0.75)
    timer.tick(at: 49, activity: .active)
    #expect(timer.fractionOfBreakLeft(at: 49) == 0.05)
}

@Test func aBreakGoesOnDrainingBetweenTicks() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active)
    // The banner can place its tide between the ticks that move the countdown too, as when it's resized, by the clock
    // they go by.
    #expect(timer.fractionOfBreakLeft(at: 5) == 0.75)
    #expect(timer.fractionOfBreakLeft(at: 6) == 0.7)
    // A tick can come late, after the break has run out. There's nothing left then, rather than less than nothing.
    #expect(timer.fractionOfBreakLeft(at: 20) == 0)
    #expect(timer.fractionOfBreakLeft(at: 35) == 0)
}

@Test func aMomentBeforeTheLastTickCountsAsTheTick() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active)
    // The timer knows the break only as of its last tick, so it doesn't make up how full it was before.
    #expect(timer.fractionOfBreakLeft(at: 4) == 0.75)
}

@Test func withReduceMotionATideStaysWhereTheLastTickLeftIt() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active)
    // By the clock, the break goes on draining after the tick, but the countdown still shows 15 of its 20 seconds.
    #expect(timer.fractionOfBreakLeft(at: 5.5) == 0.725)
    #expect(timer.fractionOfBreakLeftAtLastTick == 0.75)
    timer.tick(at: 6, activity: .active)
    #expect(timer.fractionOfBreakLeftAtLastTick == 0.7)
    // + adds a minute half a second later, before the next tick. The countdown moves at once, so the tide goes where
    // the move puts it, 73.5 of the break's 80 seconds, rather than staying where the tick left it.
    timer.moveCountdown(by: 60, at: 6.5)
    #expect(timer.fractionOfBreakLeftAtLastTick == 73.5 / 80)
}

@Test func betweenBreaksNothingDrainsBetweenTicksEither() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.tick(at: 30, activity: .active)
    // The banner that's only measured has no break running, however long ago its timer was ticked.
    #expect(timer.fractionOfBreakLeft(at: 40) == 1)
}

@Test func aLongBreakDrainsOverItsOwnLength() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, longBreakDuration: 100, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.tick(at: 25, activity: .active)
    #expect(timer.fractionOfBreakLeft(at: 25) == 0.75)
}

@Test func aBreakKeepsDrainingOverTheLengthItStartedWith() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active)
    // A break that's running keeps its length when Settings changes it, so 15 of its 20 seconds are left, not 15 of 60.
    timer.configure(workDuration: 60, breakDuration: 60, at: 5)
    #expect(timer.fractionOfBreakLeft(at: 5) == 0.75)
}

@Test func restartingABreakFillsItAgain() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 15, activity: .active)
    #expect(timer.fractionOfBreakLeft(at: 15) == 0.25)
    timer.restart(at: 15)
    #expect(timer.fractionOfBreakLeft(at: 15) == 1)
    // The break drains from full again, from the moment of the restart.
    #expect(timer.fractionOfBreakLeft(at: 20) == 0.75)
}

@Test func theTideIsRedrawnAboutAsOftenAsItsEdgeMovesAPixel() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, longBreakDuration: 300, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    // 5 minutes across 800 pixels, such as a banner 400 points wide on a Retina display.
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 800) == 0.375)
    // On a banner half as wide, the edge moves half as fast.
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 400) == 0.75)
    // The edge keeps its speed as the break drains, so halfway through it's drawn as often as at the start.
    timer.tick(at: 150, activity: .active)
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 800) == 0.375)
}

@Test func aShortBreaksTideIsRedrawnAtMost30TimesASecond() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // 20 seconds across 800 pixels would be 40 times a second.
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 800) == 1.0 / 30)
}

@Test func aBannerWithNoWidthYetStillGetsAnInterval() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // Before the banner is laid out, it has no width. It counts as a pixel wide then, so the banner asks for a frame
    // every 20 seconds, the whole break, rather than for none.
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 0) == 20)
}

@Test func theTideIsRedrawnForTheLengthTheBreakStartedWith() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // The running break keeps its 20 seconds when Settings changes the break length.
    timer.configure(workDuration: 60, breakDuration: 400, at: 5)
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 800) == 1.0 / 30)
}

@Test func theTideDrainsForWhatsLeftOfTheBreak() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5, activity: .active)
    // The banner moves the tide's edge for the 15 seconds that are left, so that it's empty as the break runs out.
    #expect(timer.timeUntilTideDrains(at: 5) == 15)
    // The banner can start the move between ticks too, by the clock they go by.
    #expect(timer.timeUntilTideDrains(at: 6) == 14)
}

@Test func aTideThatHasRunOutDrainsNoMore() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // A tick can come late, after the break has run out. The tide is empty then, and has no time left to drain over.
    #expect(timer.timeUntilTideDrains(at: 35) == 0)
}

@Test func betweenBreaksTheTideStandsStill() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    // 30 of the 60 seconds of work go by, so time has passed since the timer started, but no break has.
    timer.tick(at: 30, activity: .active)
    // With no break to drain, there's no move of the edge, rather than one over no time, which would empty the tide,
    // and no frames to ask for.
    #expect(timer.timeUntilTideDrains(at: 30) == nil)
    #expect(timer.tideRedrawInterval(bannerWidthInPixels: 800) == nil)
}

@Test func aTideDrainsOverWhatsLeftOnceTheCountdownMoves() {
    var timer = BreakTimer(workDuration: 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // 15 of the break's 20 seconds are left when a minute is added, so the break lasts 80 seconds, 75 of them still to
    // come. The edge goes back to where 75 of 80 seconds put it, and takes those 75 seconds to cross the banner.
    timer.moveCountdown(by: 60, at: 5)
    #expect(timer.fractionOfBreakLeft(at: 5) == 75.0 / 80)
    #expect(timer.timeUntilTideDrains(at: 5) == 75)
    // Taking the minute back at 10 seconds leaves 10 of 20 seconds, so the edge is halfway and takes the 10 seconds.
    timer.moveCountdown(by: -60, at: 10)
    #expect(timer.fractionOfBreakLeft(at: 10) == 0.5)
    #expect(timer.timeUntilTideDrains(at: 10) == 10)
}
