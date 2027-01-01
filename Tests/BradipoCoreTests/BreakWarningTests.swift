import BradipoCore
import Foundation
import Testing

/// The warning that comes up half a minute before a break.
private let halfAMinute = BreakWarning(lead: 30)
private let english = Locale(identifier: "en")

@Test func theWarningComesUpAtItsLeadAndCountsDownToTheBreak() {
    var timer = workInterval(left: 30.5)
    #expect(!halfAMinute.isShown(for: timer))
    timer.tick(at: 20 * 60 - 30, activity: .active)
    #expect(halfAMinute.isShown(for: timer))
    #expect(halfAMinute.text(for: timer, in: english) == "Short break in 0:30")
    timer.tick(at: 20 * 60 - 1, activity: .active)
    #expect(halfAMinute.isShown(for: timer))
    #expect(halfAMinute.text(for: timer, in: english) == "Short break in 0:01")
    // The break comes when it would have without the warning, which then makes way for it.
    #expect(timer.tick(at: 20 * 60, activity: .active) == .started)
    #expect(!halfAMinute.isShown(for: timer))
}

@Test func theWarningNamesTheKindOfBreakThatIsNext() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 1, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    timer.tick(at: 5 + 20 * 60 - 10, activity: .active)
    #expect(halfAMinute.text(for: timer, in: english) == "Long break in 0:10")
    #expect(halfAMinute.text(for: timer, in: Locale(identifier: "it")) == "Pausa lunga tra 0:10")
}

@Test func aLeadOfTenMinutesKeepsTheWidthOfItsMinutes() {
    // The notice is measured once, so its text mustn't get narrower as the minutes go under ten.
    let timer = workInterval(left: 9 * 60 + 5)
    #expect(BreakWarning(lead: 10 * 60).text(for: timer, in: english) == "Short break in 09:05")
}

@Test func turnedOffTheWarningNeverShows() {
    var timer = workInterval(left: 1)
    #expect(!BreakWarning.off.isShown(for: timer))
    #expect(!BreakWarning.off.isDue(for: timer, at: 20 * 60 - 0.5))
    // Nor while a break waits at zero.
    timer.tick(at: 20 * 60, activity: .meeting)
    #expect(!BreakWarning.off.isShown(for: timer))
}

@Test func whatStopsTheCountdownTakesTheWarningDown() {
    let warned = workInterval(left: 20)
    #expect(halfAMinute.isShown(for: warned))
    let now: TimeInterval = 20 * 60 - 20

    var paused = warned
    paused.setManuallyPaused(true, at: now)
    #expect(!halfAMinute.isShown(for: paused))
    // Resumed, the countdown goes on from there, and so does the warning.
    paused.setManuallyPaused(false, at: now + 60)
    paused.tick(at: now + 60, activity: .active)
    #expect(halfAMinute.isShown(for: paused))

    var away = warned
    away.tick(at: now, activity: .unavailable)
    #expect(!halfAMinute.isShown(for: away))
    // Nothing counts down outside working hours either, also when the whole work interval is within the lead.
    var evening = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    evening.tick(at: 1, activity: .active, withinWorkingHours: false)
    #expect(!halfAMinute.isShown(for: evening))

    var restarted = warned
    restarted.restart(at: now)
    #expect(!halfAMinute.isShown(for: restarted))
}

@Test func movingTheCountdownBringsTheWarningUpAndTakesItDown() {
    var timer = workInterval(left: 80)
    let now: TimeInterval = 20 * 60 - 80
    #expect(!halfAMinute.isShown(for: timer))
    timer.moveCountdown(by: -60, at: now)
    #expect(halfAMinute.isShown(for: timer))
    // + puts the break off, out of the lead again.
    timer.moveCountdown(by: 60, at: now)
    #expect(!halfAMinute.isShown(for: timer))
}

@Test func aSnoozeShorterThanTheLeadWarnsFromItsStart() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(!halfAMinute.isShown(for: timer))
    timer.snoozeBreak(for: 20, at: 5)
    #expect(halfAMinute.isShown(for: timer))
    #expect(halfAMinute.text(for: timer, in: english) == "Short break in 0:20")
}

@Test func aLeadLongerThanTheWorkIntervalWarnsFromItsStart() {
    let timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(halfAMinute.isShown(for: timer))
    #expect(halfAMinute.text(for: timer, in: english) == "Short break in 0:20")
}

@Test(arguments: [0, 19, 20, 21])
func theLaunchChecksForHoldsIfItsFirstTickCouldBringUpTheWarning(lead: Int) {
    let warning = BreakWarning(lead: lead)
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    timer.restart(at: 3)
    #expect(warning.isDue(fromStartOf: 20) == (lead >= 20))
    #expect(warning.isDue(fromStartOf: 20) == warning.isDue(for: timer, at: 3))
}

@Test func theGracePeriodAfterAMeetingWarnsOfTheBreakItRunsDownTo() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, meetingGracePeriod: 10, now: 0)
    // The break waits at zero for the meeting, so there's nothing to count down.
    timer.tick(at: 20 * 60, activity: .meeting)
    #expect(!halfAMinute.isShown(for: timer))
    timer.tick(at: 20 * 60 + 90, activity: .active)
    #expect(halfAMinute.isShown(for: timer))
    #expect(halfAMinute.text(for: timer, in: english) == "Short break in 0:10")
}

@Test(arguments: [ActivityState.meeting, .appInFront("Factorio"), .fullScreen("Safari"), .appOpen("Factorio")])
func whatWouldHoldTheBreakKeepsTheWarningOffTheScreen(hold: ActivityState) {
    var timer = workInterval(left: 40)
    timer.tick(at: 20 * 60 - 30, activity: hold)
    #expect(!halfAMinute.isShown(for: timer))
    // The warning is still due, so each tick goes on checking for the hold, and shows the notice once it's gone, with
    // the time left by then.
    #expect(halfAMinute.isDue(for: timer, at: 20 * 60 - 20))
    timer.tick(at: 20 * 60 - 20, activity: .active)
    #expect(halfAMinute.isShown(for: timer))
    #expect(halfAMinute.text(for: timer, in: english) == "Short break in 0:20")
}

@Test func aTickChecksForHoldsOnlyOnceTheWarningIsDue() {
    // The tick that finds the time at the lead, rather than the one before it, is the first to check.
    let timer = workInterval(left: 60)
    #expect(!halfAMinute.isDue(for: timer, at: 20 * 60 - 30.5))
    #expect(halfAMinute.isDue(for: timer, at: 20 * 60 - 30))
    #expect(!halfAMinute.isDue(for: timer, at: 20 * 60 - 30, withinWorkingHours: false))
    // The break's own tick checks as `isBreakDue` says.
    #expect(!halfAMinute.isDue(for: timer, at: 20 * 60))

    var paused = timer
    paused.setManuallyPaused(true, at: 20 * 60 - 60)
    #expect(!halfAMinute.isDue(for: paused, at: 20 * 60 - 30))

    var resting = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    resting.startBreak(at: 0, activity: .active)
    #expect(!halfAMinute.isDue(for: resting, at: 10))
}
