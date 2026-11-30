import BradipoCore
import Foundation
import Testing

/// 30 November 2026 is a Monday.
private let mondayAfternoon = moment("2026-11-30T14:00:00+01:00")

/// English as written in Britain, which orders day and month and keeps the clock as the README's examples do.
private let british = Locale(identifier: "en_GB")

/// The text for `timer` in Rome at `date`, in British English. `boundary` is the next working-hours boundary, which the
/// app works out from the hours chosen in Settings. `countdown` is when the menu bar shows the countdown, which is
/// always unless Settings chooses otherwise.
private func text(_ timer: BreakTimer, countdown: MenuBarCountdown = .always, meeting: MeetingCause? = nil,
                  boundary: Date? = nil, at date: Date = mondayAfternoon) -> StatusText {
    StatusText(for: timer, menuBarCountdown: countdown, meetingCause: meeting, nextWorkingHoursBoundary: boundary,
               at: date, in: rome, locale: british)
}

/// The 20-minute work interval that bradipo starts with, paused by hand until `end`, or until it's resumed if that's
/// nil.
private func paused(until end: Date?) -> BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.setManuallyPaused(true, until: end, at: 0)
    return timer
}

/// The 20-minute work interval that bradipo starts with, waiting outside working hours for them to begin.
private var outsideWorkingHours: BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 0, activity: .active, withinWorkingHours: false)
    return timer
}

/// A short break that's due at the end of a 20-minute work interval, which a meeting holds.
private var shortBreakHeldByAMeeting: BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .meeting)
    return timer
}

/// A short break that's due at the end of a 20-minute work interval, which a game in front holds.
private var shortBreakHeldByAnAppInFront: BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60, activity: .appInFront("Factorio"))
    return timer
}

@Test func aPauseUntilResumedSaysOnlyThatRemindersArePaused() {
    // Working hours end meanwhile, but the pause is what holds the countdown.
    #expect(text(paused(until: nil), boundary: moment("2026-11-30T17:00:00+01:00")).statusLine == "Reminders paused")
}

@Test func aPauseThatEndsLaterTheSameDaySaysTheTimeAlone() {
    // Working hours end later, but the pause is what holds the countdown.
    #expect(text(paused(until: moment("2026-11-30T15:30:00+01:00")), boundary: moment("2026-11-30T17:00:00+01:00"))
        .statusLine == "Reminders paused until 15:30")
}

@Test func aPauseThatEndsTheNextDaySaysTomorrow() {
    // Working hours end before then, but the pause is what holds the countdown.
    #expect(text(paused(until: moment("2026-12-01T09:00:00+01:00")), boundary: moment("2026-11-30T17:00:00+01:00"))
        .statusLine == "Reminders paused until tomorrow at 9:00")
}

@Test func aPauseThatEndsPartWayThroughAMinuteSaysTheSecond() {
    // A link can end a pause at 15:30:59, which "until 15:30" would make seem over from 15:30 on.
    let status = text(paused(until: moment("2026-11-30T15:30:59+01:00")))
    #expect(status.statusLine == "Reminders paused until 15:30:59")
    #expect(status.toolTip == "bradipo · Reminders paused until 15:30:59")
    #expect(status.accessibilityLabel == "bradipo, Reminders paused until 15:30:59")
    // With a day, the seconds follow "at" just the same.
    #expect(text(paused(until: moment("2026-12-01T09:00:30+01:00"))).statusLine
        == "Reminders paused until tomorrow at 9:00:30")
}

@Test func aPauseThatEndsTwoToSixDaysAheadSaysTheWeekday() {
    // From Friday, Monday is three days ahead.
    #expect(text(paused(until: moment("2026-11-30T09:00:00+01:00")), at: moment("2026-11-27T17:00:00+01:00"))
        .statusLine == "Reminders paused until Monday at 9:00")
}

@Test func aPauseThatEndsAWeekOrMoreAwaySaysTheDate() {
    // On a Monday, "Monday at 9:00" would read as today.
    #expect(text(paused(until: moment("2026-12-07T09:00:00+01:00"))).statusLine
        == "Reminders paused until 7 December at 9:00")
    // In another year, the date has its year.
    #expect(text(paused(until: moment("2027-01-04T09:00:00+01:00")), at: moment("2026-12-28T14:00:00+01:00"))
        .statusLine == "Reminders paused until 4 January 2027 at 9:00")
}

@Test func outsideWorkingHoursWithoutAStartToComeSaysNoMore() {
    // The app finds no boundary when working hours neither begin nor end in the next two weeks.
    #expect(text(outsideWorkingHours, boundary: nil).statusLine == "Outside working hours")
}

@Test func onlyTheTextOutsideWorkingHoursLooksForTheNextBoundary() {
    // Finding the boundary goes through two weeks of working hours, and the app makes the text of a countdown that runs
    // every second.
    var lookups = 0
    func boundary() -> Date? {
        lookups += 1
        return moment("2026-11-30T17:00:00+01:00")
    }
    let working = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    _ = StatusText(for: working, menuBarCountdown: .never, meetingCause: nil, nextWorkingHoursBoundary: boundary(),
                   at: mondayAfternoon, in: rome, locale: british)
    #expect(lookups == 0)
    // Outside working hours, the boundary is when reminders are back.
    let outside = StatusText(for: outsideWorkingHours, menuBarCountdown: .never, meetingCause: nil,
                             nextWorkingHoursBoundary: boundary(), at: mondayAfternoon, in: rome, locale: british)
    #expect(outside.statusLine == "Outside working hours · Back at 17:00")
    #expect(lookups == 1)
}

@Test func outsideWorkingHoursThatBeginLaterTheSameDaySaysTheTimeAlone() {
    let mondayMorning = moment("2026-11-30T07:00:00+01:00")
    #expect(text(outsideWorkingHours, boundary: moment("2026-11-30T09:00:00+01:00"), at: mondayMorning).statusLine
        == "Outside working hours · Back at 9:00")
}

@Test func outsideWorkingHoursThatBeginTheNextDaySaysTomorrow() {
    let mondayEvening = moment("2026-11-30T17:00:00+01:00")
    #expect(text(outsideWorkingHours, boundary: moment("2026-12-01T09:00:00+01:00"), at: mondayEvening).statusLine
        == "Outside working hours · Back tomorrow at 9:00")
}

@Test func outsideWorkingHoursThatBeginTwoToSixDaysAheadSaysTheWeekday() {
    // From Friday evening, hours from Monday to Friday begin again on Monday.
    let fridayEvening = moment("2026-12-04T17:00:00+01:00")
    #expect(text(outsideWorkingHours, boundary: moment("2026-12-07T09:00:00+01:00"), at: fridayEvening).statusLine
        == "Outside working hours · Back Monday at 9:00")
}

@Test func outsideWorkingHoursThatBeginAWeekOrMoreAwaySaysTheDate() {
    // Hours on Mondays alone begin again a week after they end.
    let mondayEvening = moment("2026-11-30T17:00:00+01:00")
    #expect(text(outsideWorkingHours, boundary: moment("2026-12-07T09:00:00+01:00"), at: mondayEvening).statusLine
        == "Outside working hours · Back 7 December at 9:00")
    // In another year, the date has its year.
    let mondayEveningInDecember = moment("2026-12-28T17:00:00+01:00")
    #expect(text(outsideWorkingHours, boundary: moment("2027-01-04T09:00:00+01:00"), at: mondayEveningInDecember)
        .statusLine == "Outside working hours · Back 4 January 2027 at 9:00")
}

@Test func aBreakThatTheCameraHoldsSaysSo() {
    #expect(text(shortBreakHeldByAMeeting, meeting: .camera).statusLine == "Short break due · Camera in use")
}

@Test func aBreakThatAnAppOnTheMicrophoneHoldsNamesTheApp() {
    let discord = NamedApp(id: "com.hnc.Discord", name: "Discord")
    #expect(text(shortBreakHeldByAMeeting, meeting: .microphone(discord)).statusLine
        == "Short break due · Discord is using the mic")
}

@Test func aBreakThatAnUnknownAppOnTheMicrophoneHoldsSaysTheMicIsInUse() {
    // The recording process can end before it's named.
    #expect(text(shortBreakHeldByAMeeting, meeting: .microphone(nil)).statusLine == "Short break due · Mic in use")
    // A meeting with no cause recorded reads the same.
    #expect(text(shortBreakHeldByAMeeting, meeting: nil).statusLine == "Short break due · Mic in use")
}

@Test func aLongBreakThatAMeetingHoldsSaysItsALongBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 1, now: 0)
    // The cycle's one short break runs its full length, so a long break is next.
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 20, activity: .active)
    timer.tick(at: 20 + 20 * 60, activity: .meeting)
    #expect(text(timer, meeting: .camera).statusLine == "Long break due · Camera in use")
}

@Test func aBreakThatAnAppInFrontHoldsNamesTheApp() {
    #expect(text(shortBreakHeldByAnAppInFront).statusLine == "Short break due · Factorio is in front")
}

@Test func anAppInFrontHoldsNothingBeforeABreakIsDue() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 60, activity: .appInFront("Factorio"))
    // The countdown runs on, so the menu has nothing to explain, and the menu bar already says the time left.
    #expect(text(timer, countdown: .always).statusLine == nil)
    #expect(text(timer).toolTip == "bradipo · Work interval")
    // With the sloth in the countdown's place, the line says the time left, as it does while any other app is in front.
    #expect(text(timer, countdown: .never).statusLine == "Work interval · 19:00 left")
}

@Test func timeAwaySaysTheMacIsAway() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 60, activity: .unavailable)
    #expect(text(timer).statusLine == "Paused · Mac is away")
}

@Test func whileTheCountdownAlwaysShowsAndNothingHoldsItTheMenuHasNoFirstLine() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 60, activity: .active)
    // Nothing holds the countdown, and the menu bar already says the time left.
    #expect(text(timer, countdown: .always).statusLine == nil)
    // A call before the deadline doesn't hold the countdown, and nor does a pause by hand during a break, which the
    // timer ignores.
    timer.tick(at: 120, activity: .meeting)
    #expect(text(timer, countdown: .always, meeting: .camera).statusLine == nil)
    timer.startBreak(at: 120, activity: .active)
    timer.setManuallyPaused(true, at: 125)
    #expect(text(timer, countdown: .always).statusLine == nil)
}

@Test func duringTheWorkIntervalTheTooltipAndVoiceOverSayItsTheWorkInterval() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 1, activity: .active)
    #expect(text(timer).toolTip == "bradipo · Work interval")
    #expect(text(timer).accessibilityLabel == "bradipo, Work interval, 19 minutes, 59 seconds remaining")
}

@Test func duringAShortBreakTheTooltipAndVoiceOverSayItsAShortBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 19, activity: .active)
    #expect(text(timer).toolTip == "bradipo · Short break")
    #expect(text(timer).accessibilityLabel == "bradipo, Short break, 1 second remaining")
}

@Test func duringALongBreakTheTooltipAndVoiceOverSayItsALongBreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, longBreakDuration: 5 * 60, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(text(timer).toolTip == "bradipo · Long break")
    #expect(text(timer).accessibilityLabel == "bradipo, Long break, 5 minutes remaining")
}

@Test func whilePausedTheTooltipAndVoiceOverSayOnlyWhenRemindersResume() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 8 * 60, activity: .active)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:30:00+01:00"), at: 8 * 60)
    #expect(text(timer).toolTip == "bradipo · Reminders paused until 15:30")
    // The 12 minutes the pause holds would read as how long it lasts.
    #expect(text(timer).accessibilityLabel == "bradipo, Reminders paused until 15:30")
}

@Test func outsideWorkingHoursTheTooltipAndVoiceOverSayOnlyWhenRemindersAreBack() {
    let back = text(outsideWorkingHours, boundary: moment("2026-12-07T09:00:00+01:00"),
                    at: moment("2026-12-04T17:00:00+01:00"))
    #expect(back.toolTip == "bradipo · Outside working hours · Back Monday at 9:00")
    // The countdown waits at the full work interval, which isn't how long until then.
    #expect(back.accessibilityLabel == "bradipo, Outside working hours · Back Monday at 9:00")
}

@Test func duringAMeetingTheTooltipAndVoiceOverSayOnlyWhatHoldsTheBreak() {
    let discord = NamedApp(id: "com.hnc.Discord", name: "Discord")
    let held = text(shortBreakHeldByAMeeting, meeting: .microphone(discord))
    #expect(held.toolTip == "bradipo · Short break due · Discord is using the mic")
    // The countdown holds at zero, which isn't how long the meeting lasts.
    #expect(held.accessibilityLabel == "bradipo, Short break due · Discord is using the mic")
}

@Test func whileAnAppInFrontHoldsABreakTheTooltipAndVoiceOverSayOnlyWhatHoldsIt() {
    let held = text(shortBreakHeldByAnAppInFront)
    #expect(held.toolTip == "bradipo · Short break due · Factorio is in front")
    // The countdown holds at zero, which isn't how long the app stays in front.
    #expect(held.accessibilityLabel == "bradipo, Short break due · Factorio is in front")
}

@Test func whileTheMacIsAwayTheTooltipAndVoiceOverSaySo() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 60, activity: .unavailable)
    #expect(text(timer).toolTip == "bradipo · Paused · Mac is away")
    #expect(text(timer).accessibilityLabel == "bradipo, Paused · Mac is away")
}

@Test func whileTheSlothCanTakeTheCountdownsPlaceTheMenusFirstLineSaysTheTimeLeft() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 15 * 60 + 13, activity: .active)
    // The menu bar pads the same time to 04:47.
    #expect(text(timer, countdown: .never).statusLine == "Work interval · 4:47 left")
    #expect(text(timer, countdown: .nearBreaks).statusLine == "Work interval · 4:47 left")
    // As in the menu bar, the minutes go past an hour.
    let long = BreakTimer(workDuration: 75 * 60 + 30, breakDuration: 20, now: 0)
    #expect(text(long, countdown: .never).statusLine == "Work interval · 75:30 left")
}

@Test func duringABreakTheMenusFirstLineSaysTheBreaksTimeLeft() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, longBreakDuration: 5 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 8, activity: .active)
    #expect(text(timer, countdown: .never).statusLine == "Short break · 0:12 left")
    timer.endBreak(at: 8)
    timer.startBreak(.long, at: 8, activity: .active)
    #expect(text(timer, countdown: .never).statusLine == "Long break · 5:00 left")
}

@Test func nearBreaksTheMenuKeepsItsFirstLineWhileTheMenuBarShowsTheCountdown() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    // The menu can be open as the countdown comes into the menu bar at 1:00. A line that left then would move every
    // item below it up, under a pointer that was about to click one.
    timer.tick(at: 20 * 60 - 61, activity: .active)
    #expect(!MenuBarCountdown.nearBreaks.isShown(for: timer))
    #expect(text(timer, countdown: .nearBreaks).statusLine == "Work interval · 1:01 left")
    timer.tick(at: 20 * 60 - 60, activity: .active)
    #expect(MenuBarCountdown.nearBreaks.isShown(for: timer))
    #expect(text(timer, countdown: .nearBreaks).statusLine == "Work interval · 1:00 left")
    // It stays through the break, after which the countdown leaves the menu bar again.
    timer.tick(at: 20 * 60, activity: .active)
    #expect(text(timer, countdown: .nearBreaks).statusLine == "Short break · 0:20 left")
}

@Test func whileTheSlothCanTakeTheCountdownsPlaceWhateverHoldsTheCountdownIsStillTheMenusFirstLine() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 8 * 60, activity: .active)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:30:00+01:00"), at: 8 * 60)
    // The 12 minutes the pause holds would read as how long it lasts, so the line doesn't add them.
    #expect(text(timer, countdown: .never).statusLine == "Reminders paused until 15:30")
    #expect(text(timer, countdown: .nearBreaks).statusLine == "Reminders paused until 15:30")
    // A break that's due has no time left to say.
    #expect(text(shortBreakHeldByAMeeting, countdown: .never, meeting: .camera).statusLine
        == "Short break due · Camera in use")
    #expect(text(shortBreakHeldByAnAppInFront, countdown: .never).statusLine
        == "Short break due · Factorio is in front")
}

@Test func duringASnoozeTheMenusFirstLineSaysWhenTheSnoozedBreakComes() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    timer.tick(at: 14, activity: .active)
    // What's 1:47 away is the break that was snoozed, which "Work interval" wouldn't say.
    #expect(text(timer, countdown: .never).statusLine == "Short break snoozed · 1:47 left")
}

@Test func theBreakActionTakesTheShortBreakThatsNext() {
    let timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    #expect(text(timer).breakActionTitle == "Take a Short Break")
}

@Test func theBreakActionTakesTheLongBreakThatsNext() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 1, now: 0)
    // Stopping the cycle's one short break still counts it, so a long break is next.
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    #expect(text(timer).breakActionTitle == "Take a Long Break")
}

@Test func duringAShortBreakTheBreakActionStopsIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).breakActionTitle == "Stop Short Break")
}

@Test func duringALongBreakTheBreakActionStopsIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(text(timer).breakActionTitle == "Stop Long Break")
}

@Test func withLongBreaksOffTheBreakActionCountsNothing() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, longBreaksEnabled: false, now: 0)
    #expect(text(timer).breakActionSubtitle == nil)
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).breakActionSubtitle == nil)
}

@Test func aLongBreakThatKeepsRunningAsLongBreaksTurnOffCountsNothing() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.configure(workDuration: 20 * 60, breakDuration: 20, longBreaksEnabled: false, at: 5)
    // The break still runs, but there's no next cycle to count.
    #expect(text(timer).breakActionTitle == "Stop Long Break")
    #expect(text(timer).breakActionSubtitle == nil)
}

@Test func theBreakActionCountsTheShortBreaksBeforeTheLongOne() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    #expect(text(timer).breakActionSubtitle == "3 short breaks until the long break")
    // The break that's running no longer counts as one to come.
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).breakActionSubtitle == "2 short breaks until the long break")
    timer.endBreak(at: 5)
    #expect(text(timer).breakActionSubtitle == "2 short breaks until the long break")
}

@Test func theLastShortBreakBeforeTheLongOneIsCountedInTheSingular() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 2, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    #expect(text(timer).breakActionSubtitle == "1 short break until the long break")
}

@Test func duringTheLastShortBreakOfACycleTheBreakActionSaysTheLongBreakIsNext() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    timer.startBreak(at: 10, activity: .active)
    timer.endBreak(at: 15)
    timer.startBreak(at: 20, activity: .active)
    #expect(text(timer).breakActionTitle == "Stop Short Break")
    #expect(text(timer).breakActionSubtitle == "Long break next")
}

@Test func onceTheLongBreakIsNextTheBreakActionSaysItStartsANewCycle() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    timer.startBreak(at: 10, activity: .active)
    timer.endBreak(at: 15)
    timer.startBreak(at: 20, activity: .active)
    timer.endBreak(at: 25)
    #expect(text(timer).breakActionTitle == "Take a Long Break")
    #expect(text(timer).breakActionSubtitle == "Starts a new cycle")
}

@Test func aSnoozedLongBreakTakenEarlyStartsANewCycleWithoutClaimingShortBreaksWereTaken() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    // No short break of the cycle has come yet when the long break is taken and then snoozed, which keeps it next.
    timer.startBreak(.long, at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    #expect(text(timer).breakActionTitle == "Take a Long Break")
    #expect(text(timer).breakActionSubtitle == "Starts a new cycle")
    // Restarting the timer ends the snooze, and the long break stays next.
    timer.restart(at: 2)
    #expect(text(timer).breakActionTitle == "Take a Long Break")
    #expect(text(timer).breakActionSubtitle == "Starts a new cycle")
}

@Test func lowerTheCycleWhileTheLongBreakIsNextAndTheBreakActionStillSaysItStartsANewCycle() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    timer.startBreak(at: 10, activity: .active)
    timer.endBreak(at: 15)
    timer.startBreak(at: 20, activity: .active)
    timer.endBreak(at: 25)
    // Three short breaks were taken, more than the one the cycle holds now.
    timer.configure(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 1, at: 30)
    #expect(text(timer).breakActionTitle == "Take a Long Break")
    #expect(text(timer).breakActionSubtitle == "Starts a new cycle")
}

@Test func raiseTheCycleAfterSnoozingALongBreakTakenEarlyAndTheBreakActionCountsWhatsToCome() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    // The snooze put back the count the long break ended its cycle with, 3, so a cycle of 4 has one short break left.
    timer.configure(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 4, at: 2)
    #expect(text(timer).breakActionTitle == "Take a Short Break")
    #expect(text(timer).breakActionSubtitle == "1 short break until the long break")
    // That one short break is the first of this cycle to be taken, so it mustn't claim all 4 are.
    timer.startBreak(at: 3, activity: .active)
    #expect(text(timer).breakActionSubtitle == "Long break next")
}

@Test func duringALongBreakTheBreakActionCountsTheNextCycle() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 3, now: 0)
    // A long break taken partway through a cycle starts a new one all the same.
    timer.startBreak(at: 0, activity: .active)
    timer.endBreak(at: 5)
    timer.startBreak(.long, at: 10, activity: .active)
    #expect(text(timer).breakActionSubtitle == "Next cycle · 3 short breaks")
}

@Test func aNextCycleOfOneShortBreakIsCountedInTheSingular() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 1, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(text(timer).breakActionSubtitle == "Next cycle · 1 short break")
}

/// The 20-minute work interval that bradipo starts with, a minute in, with 19:00 left and nothing due yet, as the last
/// tick found the Mac doing `activity`.
private func workInterval(during activity: ActivityState, longBreaksEnabled: Bool = true) -> BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, longBreaksEnabled: longBreaksEnabled, now: 0)
    timer.tick(at: 60, activity: activity)
    return timer
}

@Test func whileNothingKeepsABreakFromStartingByHandTheBreakActionsSayWhereTheCycleIs() {
    let status = text(workInterval(during: .active))
    #expect(status.breakActionSubtitle == "3 short breaks until the long break")
    #expect(status.longBreakActionSubtitle == "Starts a new cycle")
}

@Test func anAppOnTheMicrophoneThatKeepsABreakFromStartingByHandIsNamedUnderTheBreakActions() {
    let discord = NamedApp(id: "com.hnc.Discord", name: "Discord")
    let timer = workInterval(during: .meeting)
    #expect(!timer.canStartBreak)
    let status = text(timer, meeting: .microphone(discord))
    #expect(status.breakActionSubtitle == "Discord is using the mic")
    #expect(status.longBreakActionSubtitle == "Discord is using the mic")
    // Nothing holds the countdown yet, so the line at the top, the tooltip and VoiceOver say what they did.
    #expect(status.statusLine == nil)
    #expect(text(timer, countdown: .never, meeting: .microphone(discord)).statusLine == "Work interval · 19:00 left")
    #expect(status.toolTip == "bradipo · Work interval")
}

@Test func anUnknownAppOnTheMicrophoneThatKeepsABreakFromStartingByHandIsTheMicInUse() {
    // The recording process can end before it's named.
    let unnamed = text(workInterval(during: .meeting), meeting: .microphone(nil))
    #expect(unnamed.breakActionSubtitle == "Mic in use")
    #expect(unnamed.longBreakActionSubtitle == "Mic in use")
    // A meeting with no cause recorded reads the same.
    let uncaused = text(workInterval(during: .meeting), meeting: nil)
    #expect(uncaused.breakActionSubtitle == "Mic in use")
    #expect(uncaused.longBreakActionSubtitle == "Mic in use")
}

@Test func aCameraThatKeepsABreakFromStartingByHandIsNamedUnderTheBreakActions() {
    let status = text(workInterval(during: .meeting), meeting: .camera)
    #expect(status.breakActionSubtitle == "Camera in use")
    #expect(status.longBreakActionSubtitle == "Camera in use")
}

@Test func anAppInFrontThatKeepsABreakFromStartingByHandIsNamedUnderTheBreakActions() {
    let timer = workInterval(during: .appInFront("Factorio"))
    #expect(!timer.canStartBreak)
    let status = text(timer)
    #expect(status.breakActionSubtitle == "Factorio is in front")
    #expect(status.longBreakActionSubtitle == "Factorio is in front")
}

@Test func withLongBreaksOffTheBreakActionStillSaysWhatKeepsItFromStartingABreak() {
    // There's no cycle to count, but the greyed-out item still needs a reason.
    let status = text(workInterval(during: .meeting, longBreaksEnabled: false), meeting: .camera)
    #expect(status.breakActionSubtitle == "Camera in use")
}

@Test func whileABreakThatsDueIsHeldTheBreakActionsSayWhatHoldsIt() {
    let meeting = text(shortBreakHeldByAMeeting, meeting: .camera)
    #expect(meeting.statusLine == "Short break due · Camera in use")
    #expect(meeting.breakActionSubtitle == "Camera in use")
    #expect(meeting.longBreakActionSubtitle == "Camera in use")
    let appInFront = text(shortBreakHeldByAnAppInFront)
    #expect(appInFront.statusLine == "Short break due · Factorio is in front")
    #expect(appInFront.breakActionSubtitle == "Factorio is in front")
    #expect(appInFront.longBreakActionSubtitle == "Factorio is in front")
}

@Test func outsideWorkingHoursTheBreakActionsSayWhatKeepsThemFromStartingABreak() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 0, activity: .meeting, withinWorkingHours: false)
    // A break can be started by hand outside working hours, but not during a call.
    let status = text(timer, meeting: .camera, boundary: moment("2026-11-30T17:00:00+01:00"))
    #expect(status.breakActionSubtitle == "Camera in use")
    #expect(status.longBreakActionSubtitle == "Camera in use")
    #expect(status.statusLine == "Outside working hours · Back at 17:00")
}

@Test func aPauseByHandRatherThanACallIsWhatHoldsTheBreakActions() {
    var timer = workInterval(during: .meeting)
    timer.setManuallyPaused(true, at: 60)
    timer.tick(at: 61, activity: .meeting)
    // Ending the call wouldn't make a break start, so the actions don't name it.
    let status = text(timer, meeting: .camera)
    #expect(status.breakActionSubtitle == "3 short breaks until the long break")
    #expect(status.longBreakActionSubtitle == "Starts a new cycle")
}

@Test func timeAwayLeavesTheBreakActionsSayingWhereTheCycleIs() {
    // The line at the top already says the Mac is away.
    let status = text(workInterval(during: .unavailable))
    #expect(status.breakActionSubtitle == "3 short breaks until the long break")
    #expect(status.longBreakActionSubtitle == "Starts a new cycle")
}

@Test func duringABreakTheBreakActionSaysWhereTheCycleIsWhateverTheActivity() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // A call that starts during a break doesn't keep the break action from stopping it.
    timer.tick(at: 5, activity: .meeting)
    #expect(text(timer, meeting: .camera).breakActionTitle == "Stop Short Break")
    #expect(text(timer, meeting: .camera).breakActionSubtitle == "2 short breaks until the long break")
    timer.tick(at: 6, activity: .appInFront("Factorio"))
    #expect(text(timer).breakActionSubtitle == "2 short breaks until the long break")
}

@Test func duringASnoozeTheTooltipAndVoiceOverSayTheShortBreakIsSnoozed() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    timer.tick(at: 2, activity: .active)
    #expect(text(timer).toolTip == "bradipo · Short break snoozed")
    // As for the work interval, VoiceOver reads how long is left, which here is until the short break comes.
    #expect(text(timer).accessibilityLabel == "bradipo, Short break snoozed, 1 minute, 59 seconds remaining")
}

@Test func duringASnoozeTheTooltipAndVoiceOverSayTheLongBreakIsSnoozed() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    timer.snoozeBreak(at: 0)
    #expect(text(timer).toolTip == "bradipo · Long break snoozed")
    #expect(text(timer).accessibilityLabel == "bradipo, Long break snoozed, 2 minutes remaining")
}

@Test func aPauseDuringASnoozeIsWhatTheTooltipAndVoiceOverSay() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    timer.setManuallyPaused(true, until: moment("2026-11-30T15:30:00+01:00"), at: 1)
    // The pause holds the snooze, as it holds the work interval.
    #expect(text(timer).toolTip == "bradipo · Reminders paused until 15:30")
    #expect(text(timer).accessibilityLabel == "bradipo, Reminders paused until 15:30")
}

@Test func aMeetingThatHoldsTheBreakASnoozeEndsInIsWhatTheTooltipSays() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    // The snooze runs out during a call, which holds the short break it ends in.
    timer.tick(at: 121, activity: .meeting)
    #expect(text(timer, meeting: .camera).toolTip == "bradipo · Short break due · Camera in use")
}

@Test func anAppInFrontThatHoldsTheBreakASnoozeEndsInIsWhatTheTooltipSays() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.snoozeBreak(at: 1)
    // The snooze runs out with a game in front, which holds the short break it ends in.
    timer.tick(at: 121, activity: .appInFront("Factorio"))
    #expect(text(timer).toolTip == "bradipo · Short break due · Factorio is in front")
}

@Test func duringAShortBreakTheSnoozeActionSnoozesIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).snoozeActionTitle == "Snooze Short Break")
}

@Test func duringALongBreakTheSnoozeActionSnoozesIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(text(timer).snoozeActionTitle == "Snooze Long Break")
}

@Test func duringAShortBreakTheSnoozeLengthsAreForIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).snoozeChoicesTitle == "Snooze Short Break For")
}

@Test func duringALongBreakTheSnoozeLengthsAreForIt() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(.long, at: 0, activity: .active)
    #expect(text(timer).snoozeChoicesTitle == "Snooze Long Break For")
}

@Test func theSnoozeActionSaysWhenTheBreakComes() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, snoozeDuration: 2 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).snoozeActionSubtitle == "Back in 2 min")
}

@Test func theSnoozeActionSaysTheBreakComesNoLaterThanTheWorkInterval() {
    // A snooze lasts no longer than the work interval, so a 10-minute snooze of a 5-minute interval lasts 5 minutes.
    var timer = BreakTimer(workDuration: 5 * 60, breakDuration: 20, snoozeDuration: 10 * 60,
                           now: 0)
    timer.startBreak(at: 0, activity: .active)
    #expect(text(timer).snoozeActionSubtitle == "Back in 5 min")
}

@Test func outsideWorkingHoursTheSnoozeActionSaysTheBreakWaitsForThem() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(at: 0, activity: .active)
    // Working hours end during the break, so a snoozed break would come only a full work interval after they begin.
    timer.tick(at: 5, activity: .active, withinWorkingHours: false)
    #expect(text(timer).snoozeActionSubtitle == "Waits for working hours")
}

/// Italian as written in Italy.
private let italian = Locale(identifier: "it_IT")

/// The text for `timer` in Rome at `date`, in Italian, as `text` gives it in British English.
private func italianText(_ timer: BreakTimer, countdown: MenuBarCountdown = .always, meeting: MeetingCause? = nil,
                         boundary: Date? = nil, at date: Date = mondayAfternoon) -> StatusText {
    StatusText(for: timer, menuBarCountdown: countdown, meetingCause: meeting, nextWorkingHoursBoundary: boundary,
               at: date, in: rome, locale: italian)
}

@Test func anItalianPauseSaysWhenItEndsWithTheWordsForItsDay() {
    // Italian puts "a" before tomorrow and a weekday, "al giorno" before a date, and "alle ore" before a time.
    #expect(italianText(paused(until: moment("2026-11-30T15:30:00+01:00"))).statusLine
        == "Promemoria sospesi fino alle ore 15:30")
    #expect(italianText(paused(until: moment("2026-12-01T09:00:00+01:00"))).statusLine
        == "Promemoria sospesi fino a domani alle ore 9:00")
    #expect(italianText(paused(until: moment("2026-11-30T09:00:00+01:00")), at: moment("2026-11-27T17:00:00+01:00"))
        .statusLine == "Promemoria sospesi fino a lunedì alle ore 9:00")
    #expect(italianText(paused(until: moment("2026-12-07T09:00:00+01:00"))).statusLine
        == "Promemoria sospesi fino al giorno 7 dicembre alle ore 9:00")
}

@Test func anItalianPauseReadsRightOnEveryDayAndHour() {
    // "al" and "alle" alone would need "all’" before the 8th, the 11th and 1 o'clock, as in "all’8 dicembre" and
    // "all’1:05", while "al giorno" and "alle ore" suit them all.
    #expect(italianText(paused(until: moment("2026-12-08T09:00:00+01:00"))).statusLine
        == "Promemoria sospesi fino al giorno 8 dicembre alle ore 9:00")
    #expect(italianText(paused(until: moment("2026-12-11T09:00:00+01:00"))).statusLine
        == "Promemoria sospesi fino al giorno 11 dicembre alle ore 9:00")
    #expect(italianText(paused(until: moment("2026-12-01T01:00:00+01:00"))).statusLine
        == "Promemoria sospesi fino a domani alle ore 1:00")
    #expect(italianText(paused(until: moment("2026-12-01T01:59:00+01:00"))).statusLine
        == "Promemoria sospesi fino a domani alle ore 1:59")
    // 1 PM on a 12-hour clock, for Italian in the US.
    let twelveHours = StatusText(for: paused(until: moment("2026-12-01T13:05:00+01:00")), menuBarCountdown: .always,
                                 meetingCause: nil, nextWorkingHoursBoundary: nil, at: mondayAfternoon, in: rome,
                                 locale: .interface(current: Locale(identifier: "en_US"), localization: "it"))
    #expect(twelveHours.statusLine == "Promemoria sospesi fino a domani alle ore 1:05\u{202F}PM")
}

@Test func italianWorkingHoursSayWhenRemindersAreBackWithTheWordsForTheDay() {
    let fridayEvening = moment("2026-12-04T17:00:00+01:00")
    #expect(italianText(outsideWorkingHours, boundary: moment("2026-12-07T09:00:00+01:00"), at: fridayEvening)
        .statusLine == "Fuori dall’orario di lavoro · Si riprende lunedì alle ore 9:00")
    let mondayEvening = moment("2026-11-30T17:00:00+01:00")
    #expect(italianText(outsideWorkingHours, boundary: moment("2026-12-07T09:00:00+01:00"), at: mondayEvening)
        .statusLine == "Fuori dall’orario di lavoro · Si riprende il giorno 7 dicembre alle ore 9:00")
    #expect(italianText(outsideWorkingHours, boundary: moment("2026-12-08T09:00:00+01:00"), at: mondayEvening)
        .statusLine == "Fuori dall’orario di lavoro · Si riprende il giorno 8 dicembre alle ore 9:00")
    #expect(italianText(outsideWorkingHours, boundary: moment("2026-12-11T01:30:00+01:00"), at: mondayEvening)
        .statusLine == "Fuori dall’orario di lavoro · Si riprende il giorno 11 dicembre alle ore 1:30")
    #expect(italianText(outsideWorkingHours, boundary: moment("2026-12-01T01:00:00+01:00"), at: mondayEvening)
        .statusLine == "Fuori dall’orario di lavoro · Si riprende domani alle ore 1:00")
}

@Test func italianBreakActionsCountTheShortBreaksInTheirForm() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, shortBreaksBeforeLongBreak: 2, now: 0)
    #expect(italianText(timer).breakActionTitle == "Fai una pausa breve")
    #expect(italianText(timer).breakActionSubtitle == "2 pause brevi prima della pausa lunga")
    timer.startBreak(at: 0, activity: .active)
    #expect(italianText(timer).breakActionTitle == "Interrompi pausa breve")
    #expect(italianText(timer).snoozeActionTitle == "Posticipa pausa breve")
    #expect(italianText(timer).snoozeActionSubtitle == "Torna tra 2 min")
    timer.endBreak(at: 5)
    #expect(italianText(timer).breakActionSubtitle == "1 pausa breve prima della pausa lunga")
}

@Test func theItalianCountdownReadsInItalian() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 1, activity: .active)
    #expect(italianText(timer, countdown: .never).statusLine == "Intervallo di lavoro · 19:59 rimanenti")
    #expect(italianText(timer).toolTip == "bradipo · Intervallo di lavoro")
    #expect(italianText(timer).accessibilityLabel
        == "bradipo, Intervallo di lavoro, tempo rimanente: 19 minuti e 59 secondi")
    #expect(italianText(shortBreakHeldByAMeeting, meeting: .camera).statusLine
        == "Pausa breve in attesa · Fotocamera in uso")
}
