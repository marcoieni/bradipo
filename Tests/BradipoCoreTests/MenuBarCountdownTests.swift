@testable import BradipoCore
import Foundation
import Testing

/// The 20-minute work interval that bradipo starts with, when `seconds` of it are left.
private func workInterval(left seconds: TimeInterval) -> BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60 - seconds, activity: .active)
    return timer
}

@Test func untilSomeoneChoosesTheMenuBarShowsTheSloth() {
    let countdown = MenuBarCountdown(saved: nil)
    #expect(countdown == .never)
    #expect(!countdown.isShown(for: workInterval(left: 15 * 60)))
}

@Test func alwaysKeepsTheCountdownWhateverHoldsItAndDuringABreak() {
    var paused = workInterval(left: 15 * 60)
    paused.setManuallyPaused(true, at: 5 * 60)
    #expect(paused.pauseReason == .manual)
    #expect(MenuBarCountdown.always.isShown(for: paused))

    var outsideWorkingHours = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    outsideWorkingHours.tick(at: 60, activity: .active, withinWorkingHours: false)
    #expect(outsideWorkingHours.pauseReason == .outsideWorkingHours)
    #expect(MenuBarCountdown.always.isShown(for: outsideWorkingHours))

    var away = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    away.tick(at: 60, activity: .unavailable)
    #expect(away.pauseReason == .unavailable)
    #expect(MenuBarCountdown.always.isShown(for: away))

    var heldByAMeeting = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    heldByAMeeting.tick(at: 20 * 60, activity: .meeting)
    #expect(heldByAMeeting.pauseReason == .meeting)
    #expect(MenuBarCountdown.always.isShown(for: heldByAMeeting))

    var heldByAnAppInFront = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    heldByAnAppInFront.tick(at: 20 * 60, activity: .appInFront("Factorio"))
    #expect(heldByAnAppInFront.pauseReason == .appInFront("Factorio"))
    #expect(MenuBarCountdown.always.isShown(for: heldByAnAppInFront))

    var resting = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    resting.startBreak(at: 60, activity: .active)
    #expect(resting.phase == .resting)
    #expect(MenuBarCountdown.always.isShown(for: resting))
}

@Test func aSavedChoiceIsReadBack() {
    // The cases' names are what's saved, so renaming one would forget the choice of everyone who made it.
    #expect(MenuBarCountdown(saved: "always") == .always)
    #expect(MenuBarCountdown(saved: "nearBreaks") == .nearBreaks)
    #expect(MenuBarCountdown(saved: "duringBreaks") == .duringBreaks)
    #expect(MenuBarCountdown(saved: "never") == .never)
}

@Test func savedTextThatIsNotAChoiceReadsAsTheDefault() {
    // A preference edited by hand can hold anything.
    #expect(MenuBarCountdown(saved: "sometimes") == .never)
    #expect(MenuBarCountdown(saved: "") == .never)
}

@Test func nearBreaksTheCountdownShowsFromAMinuteBeforeABreak() {
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: workInterval(left: 61)))
    // It comes in reading 1:00.
    #expect(MenuBarCountdown.nearBreaks.isShown(for: workInterval(left: 60)))
    #expect(MenuBarCountdown.nearBreaks.isShown(for: workInterval(left: 1)))
}

@Test func nearBreaksTheCountdownShowsForAWholeBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, longBreakDuration: 5 * 60, now: 0)
    // A long break has more than a minute left for most of its length.
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
    // Once it's over, the next break is a work interval away.
    timer.tick(at: 5 * 60, activity: .active)
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
}

@Test func nearBreaksABreakThatAMeetingHoldsKeepsTheCountdown() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .meeting)
    // The break hasn't started, which would show the countdown too.
    #expect(timer.pauseReason == .meeting)
    // The countdown waits at zero, and the break starts as the meeting ends.
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
}

@Test func nearBreaksABreakThatAnAppInFrontHoldsKeepsTheCountdown() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .appInFront("Factorio"))
    // The break hasn't started, which would show the countdown too.
    #expect(timer.pauseReason == .appInFront("Factorio"))
    // The countdown waits at zero, and the break starts as soon as no app that holds breaks is in front.
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
}

@Test func nearBreaksASnoozedBreakBringsTheCountdownBackAMinuteBeforeIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 5)
    // The break is 2 minutes away again, so the sloth is back for the first of them.
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
    timer.tick(at: 65, activity: .active)
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
}

@Test func nearBreaksAPauseHidesACountdownInItsLastMinute() {
    var timer = workInterval(left: 30)
    timer.setManuallyPaused(true, at: 20 * 60 - 30)
    // The 30 seconds lead to no break until reminders resume, which could be hours away.
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
    timer.setManuallyPaused(false, at: 20 * 60)
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
}

@Test func nearBreaksAWorkIntervalOfUnderAMinuteShowsOnlyWhileItRuns() {
    var timer = BreakTimer(workDuration: 45, breakDuration: 20, now: 0)
    // Its break is never more than a minute away.
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
    // Outside working hours the countdown waits at its full 45 seconds, and time away holds it there too.
    timer.tick(at: 10, activity: .active, withinWorkingHours: false)
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
    timer.tick(at: 20, activity: .unavailable)
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
}

@Test func duringBreaksShowsTheCountdownFromTheActualStartOfABreakUntilItEnds() {
    var timer = workInterval(left: 1)
    #expect(!MenuBarCountdown.duringBreaks.isShown(for: timer))
    // The deadline passes during a meeting. The break starts as soon as the meeting ends.
    timer.tick(at: 20 * 60, activity: .meeting)
    #expect(!MenuBarCountdown.duringBreaks.isShown(for: timer))
    timer.tick(at: 20 * 60 + 1, activity: .active)
    #expect(MenuBarCountdown.duringBreaks.isShown(for: timer))
    timer.tick(at: 20 * 60 + 21, activity: .active)
    #expect(!MenuBarCountdown.duringBreaks.isShown(for: timer))
}

@Test func duringBreaksShowsAManuallyStartedLongBreakUntilItIsSnoozed() {
    var timer = workInterval(left: 15 * 60)
    timer.startBreak(.long, at: 5 * 60, activity: .active)
    #expect(MenuBarCountdown.duringBreaks.isShown(for: timer))
    timer.snoozeBreak(for: 20, at: 5 * 60 + 1)
    #expect(!MenuBarCountdown.duringBreaks.isShown(for: timer))
}

@Test func neverHidesTheCountdownDuringABreakToo() {
    var timer = workInterval(left: 1)
    #expect(!MenuBarCountdown.never.isShown(for: timer))
    timer.startBreak(at: 20 * 60 - 1, activity: .active)
    #expect(!MenuBarCountdown.never.isShown(for: timer))
}

@Test func eachChoiceShowsTheCountdownFromAMomentOn() {
    // The moments in the order they come: while working, in the minute before a break, and during the break.
    #expect(MenuBarCountdown.Moment.allCases.map(MenuBarCountdown.always.isShown(at:)) == [true, true, true])
    #expect(MenuBarCountdown.Moment.allCases.map(MenuBarCountdown.nearBreaks.isShown(at:)) == [false, true, true])
    #expect(MenuBarCountdown.Moment.allCases.map(MenuBarCountdown.duringBreaks.isShown(at:)) == [false, false, true])
    #expect(MenuBarCountdown.Moment.allCases.map(MenuBarCountdown.never.isShown(at:)) == [false, false, false])
}

@Test func eachMomentsSampleIsATimeWhenTheMenuBarDoesWhatItsRowShows() {
    // Settings draws each moment's countdown from its sample. A sample in the wrong part of the work interval would
    // show a time that the menu bar never shows for the moment's row, such as a minute before a break that `nearBreaks`
    // hasn't reached yet.
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: MenuBarCountdown.Moment.working.sample))
    #expect(MenuBarCountdown.nearBreaks.isShown(for: MenuBarCountdown.Moment.nearBreak.sample))
    #expect(!MenuBarCountdown.duringBreaks.isShown(for: MenuBarCountdown.Moment.nearBreak.sample))
    #expect(MenuBarCountdown.duringBreaks.isShown(for: MenuBarCountdown.Moment.duringBreak.sample))
}

@Test func settingsShowsEachMomentsCountdownAsItReadsThen() {
    // Some seconds into the default work interval, then a second into its last minute, then some seconds into the
    // default short break.
    #expect(MenuBarCountdown.Moment.working.sampleTime == "19:42")
    #expect(MenuBarCountdown.Moment.nearBreak.sampleTime == "00:59")
    #expect(MenuBarCountdown.Moment.duringBreak.sampleTime == "1:45")
}

@Test func theCountdownWhileWorkingShowsItAlways() {
    // No choice shows the countdown while working and not at the later moments, so the one that shows it while
    // working is `always`.
    #expect(MenuBarCountdown.never.showing(true, at: .working) == .always)
    #expect(MenuBarCountdown.duringBreaks.showing(true, at: .working) == .always)
}

@Test func theSlothDuringABreakShowsItAtEveryMoment() {
    // No choice shows the countdown before a break and not during it, so the one that shows the sloth during a break
    // is `never`.
    #expect(MenuBarCountdown.always.showing(false, at: .duringBreak) == .never)
    #expect(MenuBarCountdown.nearBreaks.showing(false, at: .duringBreak) == .never)
}

@Test func theCountdownInTheMinuteBeforeABreakShowsItDuringTheBreakToo() {
    #expect(MenuBarCountdown.never.showing(true, at: .nearBreak) == .nearBreaks)
    #expect(MenuBarCountdown.duringBreaks.showing(true, at: .nearBreak) == .nearBreaks)
}

@Test func theSlothInTheMinuteBeforeABreakShowsItWhileWorkingToo() {
    #expect(MenuBarCountdown.always.showing(false, at: .nearBreak) == .duringBreaks)
    #expect(MenuBarCountdown.nearBreaks.showing(false, at: .nearBreak) == .duringBreaks)
}

@Test func theCountdownDuringABreakLeavesTheMomentsBefore() {
    // Before the break, the sloth stays where it was.
    #expect(MenuBarCountdown.never.showing(true, at: .duringBreak) == .duringBreaks)
}

@Test func theSlothWhileWorkingLeavesTheMomentsAfter() {
    // Near and during the break, the countdown stays where it was.
    #expect(MenuBarCountdown.always.showing(false, at: .working) == .nearBreaks)
}

@Test func choosingWhatAMomentAlreadyShowsChangesNothing() {
    // The countdown during a break, which `nearBreaks` already shows, doesn't take it from the minute before.
    #expect(MenuBarCountdown.nearBreaks.showing(true, at: .duringBreak) == .nearBreaks)
    // The sloth while working, which `nearBreaks` already shows, doesn't take the countdown from the minute before.
    #expect(MenuBarCountdown.nearBreaks.showing(false, at: .working) == .nearBreaks)
}
