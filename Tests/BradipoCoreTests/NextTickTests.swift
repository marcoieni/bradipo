import BradipoCore
import Foundation
import Testing

/// How long the app waits after the last tick of `timer` before it ticks again, as the menu bar shows the countdown by
/// `countdown`. The menu is closed and VoiceOver is off unless they're given. The wall clock reads `date` for the tick,
/// 14:00 on Monday unless a test says otherwise, and `boundary` is the next working-hours boundary, which there's none
/// of while reminders run at all hours.
///
/// A time it's compared with is written `as TimeInterval` when it's a product such as `15 * 60`: `#expect` would
/// otherwise compute it as an `Int`, which never equals the optional `TimeInterval`.
func timeUntilNextTick(of timer: BreakTimer, countdown: MenuBarCountdown, menuIsOpen: Bool = false,
                       voiceOverIsRunning: Bool = false, showsBreakBanner: Bool = true, warning: BreakWarning = .off,
                       at date: Date = mondayAfternoon, boundary: Date? = nil) -> TimeInterval? {
    timer.timeUntilNextTick(menuBarCountdown: countdown, menuIsOpen: menuIsOpen, voiceOverIsRunning: voiceOverIsRunning,
                            showsBreakBanner: showsBreakBanner, warning: warning, at: date,
                            nextWorkingHoursBoundary: boundary)
}

@Test func alwaysTheCountdownTicksWithEachSecondItShows() {
    // A quarter of a second after the menu bar shows 15:00, it shows 14:59.
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60 - 0.75), countdown: .always) == 0.25)
}

@Test func neverTheAppSleepsUntilTheBreakComesDue() {
    // The sloth shows nothing that changes before the break, so the next tick is the one that starts it, at the
    // moment it comes due.
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60 - 0.75), countdown: .never) == 15 * 60 - 0.75)
}

@Test func neverABreakTicksWithEachSecondOfTheBanner() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5.25, activity: .active)
    // The banner counts down whatever the menu bar shows: from 0:15 to 0:14 in three quarters of a second.
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 0.75)
}

@Test func aBreakWithItsCountdownHiddenSleepsUntilItFinishes() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 5 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 5.25, activity: .active)
    #expect(timeUntilNextTick(of: timer, countdown: .never, showsBreakBanner: false) == 294.75)
    #expect(timer.tick(at: 300, activity: .active) == .finished)
}

@Test func aBreakWithItsBannerHiddenTicksForOtherCountdowns() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 5 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // Sample partway through a second to check when each countdown needs its next update.
    timer.tick(at: 130.25, activity: .active)
    #expect(timer.formattedRemainingTime == "2:50")
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true, showsBreakBanner: false) == 0.75)
    #expect(timeUntilNextTick(of: timer, countdown: .never, voiceOverIsRunning: true, showsBreakBanner: false) == 0.75)
    #expect(timeUntilNextTick(of: timer, countdown: .always, showsBreakBanner: false) == 0.75)
    #expect(timeUntilNextTick(of: timer, countdown: .nearBreaks, showsBreakBanner: false) == 0.75)
}

@Test func theOpenMenuTicksWithEachSecondEvenWhenTheMenuBarNeverShowsTheCountdown() {
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60 - 0.75), countdown: .never, menuIsOpen: true) == 0.25)
}

@Test func neverVoiceOverTicksWithEachSecondOfTheTimeLeft() {
    // VoiceOver reads the time left for the sloth, and it can read it at any moment.
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60 - 0.75), countdown: .never, voiceOverIsRunning: true)
        == 0.25)
}

@Test func nearBreaksTheAppSleepsUntilTheCountdownComesIn() {
    // With 60.25 seconds left, the sloth stands in for a countdown that would read 1:01. A quarter of a second from
    // now, a minute is left. A wake timed from the 61 whole seconds it would read would come three quarters of a
    // second later, with the countdown missing from the menu bar until then.
    #expect(timeUntilNextTick(of: workInterval(left: 60.25), countdown: .nearBreaks) == 0.25)
}

@Test func nearBreaksTheCountdownComesInOnTheTickThatWakesForIt() {
    var timer = workInterval(left: 15 * 60)
    #expect(timeUntilNextTick(of: timer, countdown: .nearBreaks) == 14 * 60 as TimeInterval)
    timer.tick(at: 5 * 60 + 14 * 60, activity: .active)
    // The tick finds the countdown in the menu bar, reading 1:00 as it comes in, rather than a second into the
    // minute.
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
    #expect(timer.formattedRemainingTime == "01:00")
    // From there, it ticks with each second it shows.
    #expect(timeUntilNextTick(of: timer, countdown: .nearBreaks) == 1)
}

@Test func nearBreaksTheLastMinuteTicksWithEachSecondItShows() {
    // A quarter of a second after the menu bar shows 00:30, it shows 00:29.
    #expect(timeUntilNextTick(of: workInterval(left: 30 - 0.75), countdown: .nearBreaks) == 0.25)
}

@Test func neverASnoozeSleepsUntilItsBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 5)
    #expect(timer.isSnoozed)
    // The countdown runs down to the snoozed break as it does to any other, with nothing to show before it.
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 2 * 60 as TimeInterval)
}

@Test func nearBreaksASnoozeSleepsUntilTheCountdownComesIn() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 5)
    #expect(timer.isSnoozed)
    // The snoozed break is 2 minutes away, so the countdown comes in after the first of them.
    #expect(timeUntilNextTick(of: timer, countdown: .nearBreaks) == 60)
}

@Test func neverABreakThatAMeetingHoldsRechecksEverySecond() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .meeting)
    #expect(timer.pauseReason == .meeting)
    // Nothing reports the end of a call, so the poll goes on with the sloth in the countdown's place too.
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 1)
}

@Test func aFullScreenWindowCanLeaveFullScreenWithoutSwitchingApps() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 20, activity: .fullScreen("Safari"))
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 1)
    #expect(timer.tick(at: 21, activity: .active) == .started)
}

@Test func outsideWorkingHoursFullScreenNeedsRecheckingOnlyWhileTheMenuIsOpen() {
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.tick(at: 0, activity: .fullScreen("Safari"), withinWorkingHours: false)
    #expect(!timer.canStartBreak)
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true) == 1)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == nil)
}

@Test func aBreakThatAnAppInFrontHoldsSleepsUntilWorkingHoursEnd() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .appInFront("Factorio"))
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // Another app coming to the front ticks, and so does the game quitting, so without working hours nothing comes
    // due, whatever the menu bar shows.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == nil)
    // The countdown waits at zero, so neither the open menu nor VoiceOver needs a tick before then.
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true, voiceOverIsRunning: true) == nil)
    // With the hours ending at 17:00, the app wakes then, as that starts the countdown over.
    #expect(timeUntilNextTick(of: timer, countdown: .never, boundary: moment("2026-11-30T17:00:00+01:00"))
        == 3 * 3600 as TimeInterval)
}

@Test func aBreakThatAnOpenAppHoldsRechecksOnlyForTheOpenMenu() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .appOpen("Factorio"))
    #expect(timer.pauseReason == .appOpen("Factorio"))
    // The app quitting ticks, so the break can wait for it all day without waking the Mac.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)
    #expect(timeUntilNextTick(of: timer, countdown: .never, voiceOverIsRunning: true) == nil)
    // A break can start by hand meanwhile, unless a call starts, which only a tick notices.
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true) == 1)
    timer.tick(at: 20 * 60, activity: .appOpen("Factorio"), withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true) == 1)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == nil)
}

@Test func neverABreakThatAnAppInFrontHeldRechecksEverySecondOnceAMeetingHoldsIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .appInFront("Factorio"))
    // The game quits, or another app comes to the front, during a call. The break is due, so the tick for it reads the
    // camera and microphone, and finds the call holding the break in the game's place.
    #expect(timer.isBreakDue(at: 20 * 60 + 30))
    #expect(timer.tick(at: 20 * 60 + 30, activity: .meeting) == nil)
    #expect(timer.pauseReason == .meeting)
    // Nothing reports the end of the call, so the app rechecks every second from then on.
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 1)
}

@Test func theGracePeriodAfterACallRechecksEverySecondWhateverTheMenuBarShows() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, meetingGracePeriod: 10, now: 0)
    timer.tick(at: 20 * 60, activity: .meeting)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 1)
    // A quarter of a second into a second, the poll finds the call over, which starts the grace period.
    timer.tick(at: 20 * 60 + 30.25, activity: .active)
    #expect(timer.pauseReason == nil)
    // A call that comes back during the grace period holds the break again, and only a tick notices one, so the app
    // goes on polling with the sloth in the countdown's place too. Sleeping the 10 seconds until the grace period
    // ends, it would miss a call that comes back and ends again meanwhile, and the break would start less than the
    // grace period after that call.
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 1)
    // A countdown in the menu bar shows it a second at a time, also near breaks, as it's less than a minute.
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
    #expect(timeUntilNextTick(of: timer, countdown: .nearBreaks) == 1)
    #expect(timeUntilNextTick(of: timer, countdown: .always) == 1)
    // A tick off the second, such as for the menu opening, has the next one come as the countdown shows a new second,
    // whatever the menu bar shows.
    timer.tick(at: 20 * 60 + 33.5, activity: .active)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 0.75)
    #expect(timeUntilNextTick(of: timer, countdown: .always) == 0.75)
    // Half a second before the grace period ends, the next tick comes as it ends rather than a second later, and
    // starts the break.
    timer.tick(at: 20 * 60 + 39.75, activity: .active)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 0.5)
    #expect(timer.tick(at: 20 * 60 + 40.25, activity: .active) == .started)
}

@Test func neverTheAppWakesForTheWarningAndThenTicksWithEachSecondItCounts() {
    let warning = BreakWarning(lead: 30)
    var timer = workInterval(left: 15 * 60)
    #expect(timeUntilNextTick(of: timer, countdown: .never, warning: warning) == 14 * 60 + 30 as TimeInterval)
    // The countdown in the menu bar comes in before the warning.
    #expect(timeUntilNextTick(of: timer, countdown: .nearBreaks, warning: warning) == 14 * 60 as TimeInterval)
    // With 30.25 seconds left, the notice would read 0:31, so the app waits for the last quarter of it.
    timer.tick(at: 20 * 60 - 30.25, activity: .active)
    #expect(timeUntilNextTick(of: timer, countdown: .never, warning: warning) == 0.25)
    // The timer can fire up to 0.1 s late. The notice then reads 0:30 until the end of that second.
    timer.tick(at: 20 * 60 - 29.75, activity: .active)
    #expect(timeUntilNextTick(of: timer, countdown: .never, warning: warning) == 0.75)
}

@Test func neverTheWarningsSecondsRecheckForACallThatKeepsItOffTheScreen() {
    let warning = BreakWarning(lead: 30)
    var timer = workInterval(left: 60)
    timer.tick(at: 20 * 60 - 30, activity: .meeting)
    #expect(timeUntilNextTick(of: timer, countdown: .never, warning: warning) == 1)
}

@Test func aBreakWithItsCountdownHiddenSleepsThroughTheLeadOfTheNextBreaksWarning() {
    // The warning is for the work countdown. The last seconds of a break mean nothing to it.
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    let warning = BreakWarning(lead: 30)
    #expect(timeUntilNextTick(of: timer, countdown: .never, showsBreakBanner: false, warning: warning) == 60)
    timer.tick(at: 50, activity: .active)
    #expect(timeUntilNextTick(of: timer, countdown: .never, showsBreakBanner: false, warning: warning) == 10)
}

@Test func neverTheEndOfWorkingHoursWakesTheAppWhenItComesBeforeTheBreak() {
    // At 16:55, with the hours ending at 17:00, the countdown starts over 5 minutes from now rather than run out in 15.
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60), countdown: .never,
                              at: moment("2026-11-30T16:55:00+01:00"), boundary: moment("2026-11-30T17:00:00+01:00"))
        == 5 * 60 as TimeInterval)
    // At 14:00, the break comes due before the hours end.
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60), countdown: .never,
                              at: moment("2026-11-30T14:00:00+01:00"), boundary: moment("2026-11-30T17:00:00+01:00"))
        == 15 * 60 as TimeInterval)
}

@Test func nearBreaksTheEndOfWorkingHoursWakesTheAppWhenItComesBeforeTheCountdown() {
    // At 16:55, with the hours ending at 17:00, the countdown starts over before its last minute.
    #expect(timeUntilNextTick(of: workInterval(left: 15 * 60), countdown: .nearBreaks,
                              at: moment("2026-11-30T16:55:00+01:00"), boundary: moment("2026-11-30T17:00:00+01:00"))
        == 5 * 60 as TimeInterval)
}

@Test func outsideWorkingHoursTheAppSleepsUntilTheyBegin() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 0, activity: .active, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    // At 17:00, the hours begin again on Tuesday at 9:00, 16 hours later, whatever the menu bar shows.
    let evening = moment("2026-11-30T17:00:00+01:00")
    let tuesdayMorning = moment("2026-12-01T09:00:00+01:00")
    #expect(timeUntilNextTick(of: timer, countdown: .always, at: evening, boundary: tuesdayMorning)
        == 16 * 3600 as TimeInterval)
    #expect(timeUntilNextTick(of: timer, countdown: .never, at: evening, boundary: tuesdayMorning)
        == 16 * 3600 as TimeInterval)
    // The countdown stands still, so VoiceOver needs no tick before then.
    #expect(timeUntilNextTick(of: timer, countdown: .never, voiceOverIsRunning: true, at: evening,
                              boundary: tuesdayMorning) == 16 * 3600 as TimeInterval)
}

@Test func outsideWorkingHoursTheOpenMenuRechecksEverySecond() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 0, activity: .meeting, withinWorkingHours: false)
    #expect(timer.pauseReason == .outsideWorkingHours)
    #expect(!timer.canStartBreak)
    // A break can be started by hand outside working hours, unless a call holds it. Nothing reports the end of the
    // call, so without these ticks the break actions would stay greyed out after it, whatever the menu bar shows.
    let evening = moment("2026-11-30T17:00:00+01:00")
    let tuesdayMorning = moment("2026-12-01T09:00:00+01:00")
    #expect(timeUntilNextTick(of: timer, countdown: .always, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 1)
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 1)
    // Without working hours in the next two weeks, there's nothing else to wake for.
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true, at: evening, boundary: nil) == 1)
    // With the menu closed, the app sleeps until the hours begin, as before.
    #expect(timeUntilNextTick(of: timer, countdown: .never, at: evening, boundary: tuesdayMorning)
        == 16 * 3600 as TimeInterval)
    // Without a call, the open menu rechecks all the same, so the break actions grey out as one starts.
    var noCall = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    noCall.tick(at: 0, activity: .active, withinWorkingHours: false)
    #expect(noCall.canStartBreak)
    #expect(timeUntilNextTick(of: noCall, countdown: .never, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 1)
    // While an observed app holds breaks, the menu waits for it to quit or leave the front.
    var gaming = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    gaming.tick(at: 0, activity: .appInFront("Factorio"), withinWorkingHours: false)
    #expect(gaming.pauseReason == .outsideWorkingHours)
    #expect(!gaming.canStartBreak)
    #expect(timeUntilNextTick(of: gaming, countdown: .never, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 16 * 3600 as TimeInterval)
    // The quit triggers a tick. If a call is still in progress, the open menu resumes checking for its end.
    gaming.tick(at: 1, activity: .meeting, withinWorkingHours: false)
    #expect(!gaming.canStartBreak)
    #expect(timeUntilNextTick(of: gaming, countdown: .never, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 1)
}

@Test func outsideWorkingHoursAPauseOrTimeAwayLeavesTheOpenMenuAsleep() {
    let evening = moment("2026-11-30T17:00:00+01:00")
    let tuesdayMorning = moment("2026-12-01T09:00:00+01:00")
    // A pause by hand keeps the break actions greyed out whatever a call does, so the open menu has nothing to
    // recheck.
    var paused = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    paused.setManuallyPaused(true, at: 0)
    paused.tick(at: 0, activity: .meeting, withinWorkingHours: false)
    #expect(paused.pauseReason == .manual)
    #expect(timeUntilNextTick(of: paused, countdown: .never, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 16 * 3600 as TimeInterval)
    // So does time away, which notifications report the end of, though it's outside working hours that the countdown
    // waits for.
    var away = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    away.tick(at: 0, activity: .unavailable, withinWorkingHours: false)
    #expect(away.pauseReason == .outsideWorkingHours)
    #expect(timeUntilNextTick(of: away, countdown: .never, menuIsOpen: true, at: evening, boundary: tuesdayMorning)
        == 16 * 3600 as TimeInterval)
}

@Test func aTimedPauseSleepsUntilItEnds() {
    var timer = workInterval(left: 15 * 60)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:00:00+01:00"), at: 5 * 60)
    // At 14:00, the pause ends an hour later, whatever the menu bar shows.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == 3600)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == 3600)
    // The countdown stands still, so neither the open menu nor VoiceOver needs a tick before then.
    #expect(timeUntilNextTick(of: timer, countdown: .never, menuIsOpen: true, voiceOverIsRunning: true) == 3600)
    // With the hours ending at 14:30, the app wakes then too, as that starts the paused countdown over.
    #expect(timeUntilNextTick(of: timer, countdown: .never, boundary: moment("2026-11-30T14:30:00+01:00")) == 1800)
    // With the hours ending at 17:00 instead, the pause's end comes first.
    #expect(timeUntilNextTick(of: timer, countdown: .never, boundary: moment("2026-11-30T17:00:00+01:00")) == 3600)
}

@Test func aPauseUntilResumedSleepsUntilWorkingHoursBeginOrEnd() {
    var timer = workInterval(left: 15 * 60)
    timer.setManuallyPaused(true, at: 5 * 60)
    // Resuming from the menu ticks on its own, so without working hours nothing comes due.
    #expect(timeUntilNextTick(of: timer, countdown: .always) == nil)
    #expect(timeUntilNextTick(of: timer, countdown: .never) == nil)
    // With the hours ending at 17:00, the app wakes then, as that starts the paused countdown over.
    #expect(timeUntilNextTick(of: timer, countdown: .never, boundary: moment("2026-11-30T17:00:00+01:00"))
        == 3 * 3600 as TimeInterval)
}

@Test func aCountdownThatTicksEverySecondDoesNotLookForTheNextWorkingHoursBoundary() {
    // Finding the boundary goes through two weeks of working hours, which the app would otherwise do every second.
    var lookups = 0
    func boundary() -> Date? {
        lookups += 1
        return moment("2026-11-30T14:05:00+01:00")
    }
    let timer = workInterval(left: 15 * 60)
    #expect(timer.timeUntilNextTick(menuBarCountdown: .always, menuIsOpen: false, voiceOverIsRunning: false,
                                    at: mondayAfternoon, nextWorkingHoursBoundary: boundary()) == 1)
    #expect(lookups == 0)
    // The sloth in the countdown's place does need it, to wake as the hours end.
    #expect(timer.timeUntilNextTick(menuBarCountdown: .never, menuIsOpen: false, voiceOverIsRunning: false,
                                    at: mondayAfternoon, nextWorkingHoursBoundary: boundary())
        == 5 * 60 as TimeInterval)
    #expect(lookups == 1)
}

/// Ticks bradipo's first 20-minute work interval and its 2-minute break as the app does, with the menu closed and
/// VoiceOver off, at each moment that `timeUntilNextTick` asks for. It stops as the break runs its full length, and
/// returns how many times the app woke for a tick, and when the break started.
private func wakesForAWorkIntervalAndItsBreak(countdown: MenuBarCountdown, warning: BreakWarning = .off)
    -> (wakes: Int, breakStart: TimeInterval?) {
    var timer = BreakTimer(workDuration: BreakTimer.defaultWorkDuration,
                           breakDuration: BreakTimer.defaultShortBreakDuration, now: 0)
    // The countdown starts with a tick, which isn't a wake.
    timer.tick(at: 0, activity: .active)
    var now: TimeInterval = 0
    var breakStart: TimeInterval?
    // Far more wakes than a tick every second would take, so a schedule that stalls fails rather than hangs.
    for wakes in 1...10_000 {
        guard let delay = timeUntilNextTick(of: timer, countdown: countdown, warning: warning) else { break }
        now += delay
        switch timer.tick(at: now, activity: .active) {
        case .started: breakStart = now
        case .finished: return (wakes, breakStart)
        case nil: break
        }
    }
    // The app would never tick again, or not before many more wakes than these.
    return (.max, breakStart)
}

@Test func alwaysTheAppWakesEverySecondOfAWorkIntervalAndItsBreak() {
    // 1,200 seconds of work and 120 of the break are visible in the menu bar.
    let always = wakesForAWorkIntervalAndItsBreak(countdown: .always)
    #expect(always.wakes == 1320)
    #expect(always.breakStart == 20 * 60 as TimeInterval)
}

@Test func nearBreaksTheAppWakesForTheLastMinuteAndEachSecondOfItAndOfTheBreak() {
    // One wake as the countdown comes in, 60 for the seconds of the last minute, and 120 for those of the break.
    let nearBreaks = wakesForAWorkIntervalAndItsBreak(countdown: .nearBreaks)
    #expect(nearBreaks.wakes == 181)
    // The break isn't late for the long sleep before it.
    #expect(nearBreaks.breakStart == 20 * 60 as TimeInterval)
}

@Test func duringBreaksTheAppSleepsUntilTheBreakAndTicksEachSecondOfIt() {
    let duringBreaks = wakesForAWorkIntervalAndItsBreak(countdown: .duringBreaks)
    // One wake starts the break, then each of its 120 seconds updates the countdown.
    #expect(duringBreaks.wakes == 121)
    #expect(duringBreaks.breakStart == 20 * 60 as TimeInterval)
}

@Test func neverTheAppWakesForTheBreakAndEachSecondOfIt() {
    // One wake as the break comes due, and 120 for the seconds of the banner.
    let never = wakesForAWorkIntervalAndItsBreak(countdown: .never)
    #expect(never.wakes == 121)
    // The break isn't late for the long sleep before it.
    #expect(never.breakStart == 20 * 60 as TimeInterval)
}

@Test func neverTheWarningWakesTheAppOnlyForItsOwnSeconds() {
    // One wake as the warning comes up, 30 for its seconds, the last of which starts the break, and 120 for the break.
    let warned = wakesForAWorkIntervalAndItsBreak(countdown: .never, warning: BreakWarning(lead: 30))
    #expect(warned.wakes == 151)
    // The warning doesn't put the break off.
    #expect(warned.breakStart == 20 * 60 as TimeInterval)
}
