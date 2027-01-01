import BradipoCore
import Foundation
import Testing

private func command(_ link: String, at now: Date = mondayAfternoon, in calendar: Calendar = rome)
    throws(RemoteCommand.ParseError) -> RemoteCommand {
    try RemoteCommand(URL(string: link)!, now: now, calendar: calendar)
}

/// Why the link is turned away, or nil if it isn't.
private func rejection(_ link: String) -> RemoteCommand.ParseError? {
    do {
        _ = try command(link)
        return nil
    } catch {
        return error
    }
}

@Test func eachMenuActionHasALink() throws {
    #expect(try command("bradipo://pause") == .pause(until: nil))
    #expect(try command("bradipo://resume") == .resume)
    #expect(try command("bradipo://toggle-pause") == .togglePause(until: nil))
    #expect(try command("bradipo://take-break") == .takeBreak)
    #expect(try command("bradipo://take-long-break") == .takeLongBreak)
    #expect(try command("bradipo://stop-break") == .stopBreak)
    #expect(try command("bradipo://snooze-break") == .snoozeBreak)
    #expect(try command("bradipo://restart-timer") == .restartTimer)
    // A minute, as the − and + buttons move the countdown.
    #expect(try command("bradipo://remove-time") == .removeTime(minutes: 1))
    #expect(try command("bradipo://add-time") == .addTime(minutes: 1))
    #expect(try command("bradipo://settings") == .openSettings)
}

@Test func bothPauseCommandsCanSayWhenThePauseEnds() throws {
    #expect(try command("bradipo://pause?minutes=30") == .pause(until: moment("2026-11-30T14:30:00+01:00")))
    #expect(try command("bradipo://pause?until=17:30") == .pause(until: moment("2026-11-30T17:30:00+01:00")))
    #expect(try command("bradipo://toggle-pause?minutes=30")
        == .togglePause(until: moment("2026-11-30T14:30:00+01:00")))
    #expect(try command("bradipo://toggle-pause?until=17:30")
        == .togglePause(until: moment("2026-11-30T17:30:00+01:00")))
}

@Test func theSchemeAndTheCommandCanBeInAnyCase() throws {
    #expect(try command("BRADIPO://PAUSE") == .pause(until: nil))
    #expect(try command("Bradipo://Take-Long-Break") == .takeLongBreak)
}

@Test func aLinkCanHaveAnEmptyQuery() throws {
    #expect(try command("bradipo://pause?") == .pause(until: nil))
}

@Test func aLinkCanEndInASlash() throws {
    #expect(try command("bradipo://resume/") == .resume)
    #expect(try command("bradipo://pause/?minutes=30") == .pause(until: moment("2026-11-30T14:30:00+01:00")))
}

@Test func minutesAreRoundedUpToTheWholeMinuteAsInTheMenu() throws {
    #expect(try command("bradipo://pause?minutes=60", at: moment("2026-11-30T14:00:45+01:00"))
        == .pause(until: moment("2026-11-30T15:01:00+01:00")))
    // A length that already ends on a whole minute isn't stretched to the next one.
    #expect(try command("bradipo://pause?minutes=60") == .pause(until: moment("2026-11-30T15:00:00+01:00")))
}

@Test func aPauseCanLastUpToAWeek() throws {
    #expect(try command("bradipo://pause?minutes=10080") == .pause(until: moment("2026-12-07T14:00:00+01:00")))
    #expect(rejection("bradipo://pause?minutes=10081") == .invalidMinutes)
}

@Test func minutesAreDigitsAlone() {
    #expect(rejection("bradipo://pause?minutes=1.5") == .invalidMinutes)
    #expect(rejection("bradipo://pause?minutes=thirty") == .invalidMinutes)
    // A sign or a space isn't part of a length, though `Int` reads past a "+".
    #expect(rejection("bradipo://pause?minutes=+5") == .invalidMinutes)
    #expect(rejection("bradipo://pause?minutes=%2B5") == .invalidMinutes)
    #expect(rejection("bradipo://pause?minutes=-5") == .invalidMinutes)
    #expect(rejection("bradipo://pause?minutes=%205") == .invalidMinutes)
}

@Test func minutesStartFromOne() throws {
    #expect(try command("bradipo://pause?minutes=1") == .pause(until: moment("2026-11-30T14:01:00+01:00")))
    #expect(rejection("bradipo://pause?minutes=0") == .invalidMinutes)
}

@Test func theCountdownMovesByUpTo99Minutes() throws {
    #expect(try command("bradipo://add-time?minutes=99") == .addTime(minutes: 99))
    #expect(try command("bradipo://remove-time?minutes=99") == .removeTime(minutes: 99))
    // The countdown goes no further than 99:59, so a longer move could never be made.
    #expect(rejection("bradipo://add-time?minutes=100") == .invalidMinutes)
    #expect(rejection("bradipo://remove-time?minutes=100") == .invalidMinutes)
}

@Test func theCountdownMovesByAtLeastAMinute() throws {
    #expect(try command("bradipo://remove-time?minutes=1") == .removeTime(minutes: 1))
    #expect(rejection("bradipo://remove-time?minutes=0") == .invalidMinutes)
    #expect(rejection("bradipo://add-time?minutes=0") == .invalidMinutes)
}

@Test func minutesToMoveTheCountdownAreDigitsAlone() {
    #expect(rejection("bradipo://add-time?minutes=five") == .invalidMinutes)
    #expect(rejection("bradipo://add-time?minutes=1.5") == .invalidMinutes)
    // A sign doesn't choose the direction: `remove-time` does. `Int` would read past the "+".
    #expect(rejection("bradipo://add-time?minutes=+5") == .invalidMinutes)
    #expect(rejection("bradipo://add-time?minutes=-5") == .invalidMinutes)
}

@Test func minutesTooManyForANumberAreTurnedAway() {
    // Twenty 9s don't fit in an `Int`, which mustn't wrap them into a length.
    #expect(rejection("bradipo://pause?minutes=99999999999999999999") == .invalidMinutes)
}

@Test func untilTakesADateAndTimeWithItsOffset() throws {
    #expect(try command("bradipo://pause?until=2026-12-01T09:00:00+01:00")
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    #expect(try command("bradipo://pause?until=2026-12-01T08:00Z")
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    #expect(try command("bradipo://pause?until=2026-12-01T03:00-05:00")
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
}

@Test func untilCanHaveAFractionOfASecond() throws {
    // JavaScript's `toISOString()` always writes milliseconds, so a script can pass its result on as it is.
    #expect(try command("bradipo://pause?until=2026-12-01T08:00:00.000Z")
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    #expect(try command("bradipo://pause?until=2026-12-01T08:00:00.500Z")
        == .pause(until: moment("2026-12-01T09:00:00+01:00").addingTimeInterval(0.5)))
    #expect(try command("bradipo://pause?until=2026-12-01T09:00:00.25")
        == .pause(until: moment("2026-12-01T09:00:00+01:00").addingTimeInterval(0.25)))
}

@Test func aFractionJustBeforeTheClocksGoBackStaysInSummerTime() throws {
    // Rome's clocks go back from 3:00 to 2:00 on Sunday 25 October 2026. A fraction this close to a whole second
    // rounds onto 3:00 summer time, which mustn't move the moment into the hour the clocks repeat.
    let saturday = moment("2026-10-24T12:00:00+02:00")
    #expect(try command("bradipo://pause?until=2026-10-25T02:59:59.99999999", at: saturday)
        == command("bradipo://pause?until=2026-10-25T02:59:59.99999999+02:00", at: saturday))
}

@Test func aPlusInTheOffsetCanBeTypedAsItIs() throws {
    // `URLComponents` doesn't read a "+" in the query as a space, as an HTML form would.
    #expect(try command("bradipo://pause?until=2026-12-01T09:00+01:00")
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    #expect(try command("bradipo://pause?until=2026-12-01T09:00%2B01:00")
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    // A "+" that the app sending the link turned into a space leaves no sign, so it's no offset.
    #expect(rejection("bradipo://pause?until=2026-12-01T09:00%2001:00") == .invalidMoment)
}

@Test func untilWithoutAnOffsetIsOnTheClockOfTheCalendarsTimeZone() throws {
    #expect(try command("bradipo://pause?until=2026-12-01T09:00") == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    #expect(try command("bradipo://pause?until=2026-12-01T09:00", in: calendar(in: "Asia/Tokyo"))
        == .pause(until: moment("2026-12-01T09:00:00+09:00")))
}

@Test func untilDatesAreGregorianWhateverTheCalendar() throws {
    // Gregorian 2026 is 2569 in the Buddhist calendar, so reading the year with it would land in 1483.
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = rome.timeZone
    #expect(try command("bradipo://pause?until=2026-12-01T09:00", in: buddhist)
        == .pause(until: moment("2026-12-01T09:00:00+01:00")))
}

@Test func untilASkippedTimeEndsThePauseAsTheClocksJump() throws {
    // Rome's clocks go from 2:00 to 3:00 on Sunday 29 March 2026, so 2:30 never shows.
    #expect(try command("bradipo://pause?until=2026-03-29T02:30", at: moment("2026-03-28T22:00:00+01:00"))
        == .pause(until: moment("2026-03-29T03:00:00+02:00")))
}

@Test func aFractionOfASkippedSecondEndsThePauseAsTheClocksJump() throws {
    let before = moment("2026-03-29T01:00:00+01:00")
    let jump = moment("2026-03-29T03:00:00+02:00")
    #expect(try command("bradipo://pause?until=2026-03-29T02:30:00.500", at: before) == .pause(until: jump))
    // The clock does show 03:00:00.500, half a second after the jump.
    #expect(try command("bradipo://pause?until=2026-03-29T03:00:00.500", at: before)
        == .pause(until: jump.addingTimeInterval(0.5)))
}

@Test func aTimeAloneIsLaterToday() throws {
    #expect(try command("bradipo://pause?until=14:01") == .pause(until: moment("2026-11-30T14:01:00+01:00")))
    #expect(try command("bradipo://pause?until=17:30:15") == .pause(until: moment("2026-11-30T17:30:15+01:00")))
}

@Test func aTimeAloneThatHasGoneByTodayIsTomorrow() throws {
    // An hour can do without its leading zero.
    #expect(try command("bradipo://pause?until=9:00") == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    #expect(try command("bradipo://pause?until=09:00") == .pause(until: moment("2026-12-01T09:00:00+01:00")))
    // Today's 14:00 is now, which isn't still to come.
    #expect(try command("bradipo://pause?until=14:00") == .pause(until: moment("2026-12-01T14:00:00+01:00")))
}

@Test func aTimeAloneCanBeJustPastMidnight() throws {
    #expect(try command("bradipo://pause?until=0:10", at: moment("2026-11-30T23:50:00+01:00"))
        == .pause(until: moment("2026-12-01T00:10:00+01:00")))
}

@Test func aTimeAloneTomorrowFollowsTheClocksAsTheyChange() throws {
    // Rome's clocks go forward overnight, so 9:00 on Sunday comes 22 hours after 10:00 on Saturday, not 23.
    #expect(try command("bradipo://pause?until=9:00", at: moment("2026-03-28T10:00:00+01:00"))
        == .pause(until: moment("2026-03-29T09:00:00+02:00")))
}

@Test func aTimeAloneThatTheClocksSkipEndsThePauseAsTheyJump() throws {
    // Rome's clocks go from 2:00 to 3:00 on Sunday 29 March 2026, so 2:30 never shows that night.
    #expect(try command("bradipo://pause?until=2:30", at: moment("2026-03-29T01:00:00+01:00"))
        == .pause(until: moment("2026-03-29T03:00:00+02:00")))
}

@Test func aTimeAloneThatTheClocksShowTwiceCountsTheFirstTime() throws {
    // Rome's clocks go back from 3:00 to 2:00 on Sunday 25 October 2026. At the first 2:45, today's 2:30 has gone by,
    // so the pause lasts until 2:30 tomorrow, though the clock shows 2:30 again 45 minutes later. That's a choice:
    // it only matters during one repeated hour a year, and the menu says when the pause ends.
    #expect(try command("bradipo://pause?until=2:30", at: moment("2026-10-25T02:45:00+02:00"))
        == .pause(until: moment("2026-10-26T02:30:00+01:00")))
}

@Test func untilMustBeStillToCome() {
    #expect(rejection("bradipo://pause?until=2026-11-30T13:59+01:00") == .momentHasPassed)
    #expect(rejection("bradipo://pause?until=2026-11-30T14:00:00+01:00") == .momentHasPassed)
    #expect(rejection("bradipo://pause?until=2026-11-30T14:00") == .momentHasPassed)
}

@Test func untilMustBeInAFormatTheLinkCanUse() {
    #expect(rejection("bradipo://pause?until=tomorrow") == .invalidMoment)
    // A date needs its time, and a time needs its minutes.
    #expect(rejection("bradipo://pause?until=2026-12-01") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=9") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=2026-12-01%2009:00") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=2026-12-01T9:00") == .invalidMoment)
    // A fraction belongs to the seconds, and a time alone doesn't take one.
    #expect(rejection("bradipo://pause?until=2026-12-01T09:00.5Z") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=17:30:15.5") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=2026-12-01T09:00+0100") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=5pm") == .invalidMoment)
}

@Test func untilMustBeAMomentThatExists() {
    // Rather than 2 March.
    #expect(rejection("bradipo://pause?until=2027-02-30T09:00") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=2026-13-01T09:00") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=24:00") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=9:60") == .invalidMoment)
    #expect(rejection("bradipo://pause?until=2026-12-01T09:00+01:60") == .invalidMoment)
}

@Test func onlyBradipoLinksAreRead() {
    #expect(rejection("https://pause") == .notABradipoLink)
    #expect(rejection("file:///pause") == .notABradipoLink)
}

@Test func aLinkHoldsNothingButACommandAndItsParameters() {
    #expect(rejection("bradipo://pause/30") == .unexpectedPart)
    #expect(rejection("bradipo://pause//") == .unexpectedPart)
    #expect(rejection("bradipo://pause#now") == .unexpectedPart)
    #expect(rejection("bradipo://me@pause") == .unexpectedPart)
    #expect(rejection("bradipo://me:secret@pause") == .unexpectedPart)
    // Bytes that aren't UTF-8 leave `URLComponents` with no user or fragment to give, rather than a wrong one.
    #expect(rejection("bradipo://%FF@pause") == .unexpectedPart)
    #expect(rejection("bradipo://pause#%FF") == .unexpectedPart)
    #expect(rejection("bradipo://pause:30") == .unexpectedPart)
    // Without "//" the command would be a path.
    #expect(rejection("bradipo:pause") == .unexpectedPart)
    // `URLComponents` has no port to give for these, rather than one that's wrong.
    #expect(rejection("bradipo://pause:99999999999999999999") == .unexpectedPart)
    #expect(rejection("bradipo://pause:") == .unexpectedPart)
    // Bytes that aren't UTF-8 leave `URLComponents` with no decoded path to give.
    #expect(rejection("bradipo://pause/%FF") == .unexpectedPart)
}

@Test func unknownCommandsAreTurnedAway() {
    #expect(rejection("bradipo://quit") == .unknownCommand)
    #expect(rejection("bradipo://take-a-break") == .unknownCommand)
    // A command is written out, not percent-encoded.
    #expect(rejection("bradipo://p%61use") == .unknownCommand)
    #expect(rejection("bradipo://") == .unknownCommand)
}

@Test func aMistypedParameterIsTurnedAway() {
    // Ignoring it would pause until resumed, rather than for the half hour that was asked for.
    #expect(rejection("bradipo://pause?minute=30") == .unexpectedParameter)
    #expect(rejection("bradipo://toggle-pause?Minutes=30") == .unexpectedParameter)
    // Ignoring it would move the countdown a minute, rather than the five that were asked for.
    #expect(rejection("bradipo://add-time?minute=5") == .unexpectedParameter)
}

@Test func theTimeCommandsTakeOnlyMinutes() {
    // Unlike a pause, a move of the countdown has no moment to go until.
    #expect(rejection("bradipo://add-time?until=17:00") == .unexpectedParameter)
    #expect(rejection("bradipo://remove-time?minutes=5&until=17:00") == .unexpectedParameter)
}

@Test func commandsWithoutParametersTakeNone() {
    // A take-break link with minutes could be meant as a break of that length, which links can't ask for.
    #expect(rejection("bradipo://take-break?minutes=5") == .unexpectedParameter)
    // Nor can a link ask for a snooze of its own length.
    #expect(rejection("bradipo://snooze-break?minutes=5") == .unexpectedParameter)
    #expect(rejection("bradipo://resume?minutes=30") == .unexpectedParameter)
    #expect(rejection("bradipo://settings?section=rhythm") == .unexpectedParameter)
}

@Test func aParameterComesOnce() {
    #expect(rejection("bradipo://pause?minutes=30&minutes=60") == .repeatedParameter)
    #expect(rejection("bradipo://pause?until=17:00&until=18:00") == .repeatedParameter)
    #expect(rejection("bradipo://add-time?minutes=5&minutes=10") == .repeatedParameter)
}

@Test func minutesAndUntilDoNotGoTogether() {
    #expect(rejection("bradipo://pause?minutes=30&until=17:00") == .conflictingParameters)
}

@Test func aValueThatIsNotUTF8IsNoValue() {
    // `URLComponents` can't decode `%FF` and gives no value for it, which mustn't pass for one.
    #expect(rejection("bradipo://pause?minutes=%FF") == .missingValue)
    #expect(rejection("bradipo://take-break?x=%FF") == .missingValue)
}

@Test func aParameterNeedsAValue() {
    #expect(rejection("bradipo://pause?minutes") == .missingValue)
    #expect(rejection("bradipo://pause?minutes=") == .missingValue)
    #expect(rejection("bradipo://pause?until=") == .missingValue)
    #expect(rejection("bradipo://remove-time?minutes=") == .missingValue)
}

// What a command does depends on what the menu offers at that moment.

private let halfPastTwo = moment("2026-11-30T14:30:00+01:00")

private var working: BreakTimer { BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0) }

private var resting: BreakTimer {
    var timer = working
    timer.startBreak(at: 0, activity: .active)
    return timer
}

private var paused: BreakTimer {
    var timer = working
    timer.setManuallyPaused(true, at: 0)
    return timer
}

@Test func pauseWorksWhileWorking() {
    #expect(RemoteCommand.pause(until: halfPastTwo).action(for: working) == .pause(until: halfPastTwo))
}

@Test func pauseWhilePausedChangesWhenThePauseEnds() {
    // As choosing again under Pause Reminders does.
    #expect(RemoteCommand.pause(until: halfPastTwo).action(for: paused) == .pause(until: halfPastTwo))
}

@Test func pauseWorksDuringABreak() {
    // The menu has no pause button then, but the timer's pause snoozes the break first, as the menu's snooze and
    // pause buttons would one after the other.
    #expect(RemoteCommand.pause(until: nil).action(for: resting) == .pause(until: nil))
}

@Test func resumeEndsAPauseByHand() {
    #expect(RemoteCommand.resume.action(for: paused) == .resume)
}

@Test func resumeWithoutAPauseDoesNothing() {
    // The menu shows Resume Reminders only while reminders are paused by hand.
    #expect(RemoteCommand.resume.action(for: working) == nil)
}

@Test func toggleResumesAPauseByHand() {
    #expect(RemoteCommand.togglePause(until: halfPastTwo).action(for: paused) == .resume)
}

@Test func toggleOtherwisePausesUntilItsEnd() {
    #expect(RemoteCommand.togglePause(until: halfPastTwo).action(for: working) == .pause(until: halfPastTwo))
}

@Test func toggleDuringABreakPauses() {
    // Reminders aren't paused by hand during a break, as the timer holds no pause then, so there's nothing to resume.
    #expect(!resting.isManuallyPaused)
    #expect(RemoteCommand.togglePause(until: nil).action(for: resting) == .pause(until: nil))
    #expect(RemoteCommand.togglePause(until: halfPastTwo).action(for: resting) == .pause(until: halfPastTwo))
}

private var strictlyResting: BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 5 * 60, now: 0)
    timer.strictBreaks = true
    timer.startBreak(at: 0, activity: .active)
    return timer
}

@Test(arguments: [RemoteCommand.stopBreak, .snoozeBreak, .pause(until: nil), .pause(until: halfPastTwo),
                  .togglePause(until: nil), .togglePause(until: halfPastTwo), .removeTime(minutes: 1)])
func linksThatCutABreakShortDoNothingDuringAStrictOne(command: RemoteCommand) {
    // The menu greys out what they'd do. Each of them works during any other break, as the other tests check.
    #expect(command.action(for: strictlyResting) == nil)
}

@Test func linksThatMakeABreakLongerWorkDuringAStrictOne() {
    #expect(RemoteCommand.addTime(minutes: 1).action(for: strictlyResting) == .moveCountdown(by: 60))
    #expect(RemoteCommand.restartTimer.action(for: strictlyResting) == .restartTimer)
}

@Test func removeTimeTakesBackOnlyWhatWasAddedToAStrictBreak() {
    var timer = strictlyResting
    timer.moveCountdown(by: 2 * 60, at: 0)
    #expect(RemoteCommand.removeTime(minutes: 3).action(for: timer) == nil)
    #expect(RemoteCommand.removeTime(minutes: 2).action(for: timer) == .moveCountdown(by: -2 * 60))
    timer.moveCountdown(by: -2 * 60, at: 0)
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: timer) == nil)
}

@Test func takeBreakStartsOneWhileWorking() {
    #expect(RemoteCommand.takeBreak.action(for: working) == .takeBreak)
}

@Test func takeBreakIsOfferedThoughTheLastTickSawAMeeting() {
    // The meeting may have ended since. Starting a break takes a fresh look at the Mac and lets the timer turn it
    // down then, so the action doesn't go by `canStartBreak`, which reads what the last tick saw.
    var timer = working
    timer.tick(at: 1, activity: .meeting)
    #expect(!timer.canStartBreak)
    #expect(RemoteCommand.takeBreak.action(for: timer) == .takeBreak)
}

@Test func takeBreakDuringABreakDoesNothing() {
    // The menu's break action stops a running break, but a link that asks for a break mustn't.
    #expect(RemoteCommand.takeBreak.action(for: resting) == nil)
}

@Test func takingABreakWhilePausedDoesNothing() {
    // The menu greys out both break actions while reminders are paused by hand.
    #expect(RemoteCommand.takeBreak.action(for: paused) == nil)
    #expect(RemoteCommand.takeLongBreak.action(for: paused) == nil)
}

@Test func takeLongBreakStartsOneWhileWorking() {
    #expect(RemoteCommand.takeLongBreak.action(for: working) == .takeLongBreak)
}

@Test func takeLongBreakWithLongBreaksOffDoesNothing() {
    // The menu hides it. Trying anyway would tick first, which at the end of a work interval starts the short break
    // that's due, without its sound.
    let shortBreaksOnly = BreakTimer(workDuration: 20 * 60, breakDuration: 20, longBreaksEnabled: false, now: 0)
    #expect(RemoteCommand.takeLongBreak.action(for: shortBreaksOnly) == nil)
}

@Test func takeLongBreakDuringABreakDoesNothing() {
    // The menu hides it during a break, and it mustn't cut a short break off for a long one.
    #expect(RemoteCommand.takeLongBreak.action(for: resting) == nil)
}

@Test func stopBreakEndsARunningBreak() {
    #expect(RemoteCommand.stopBreak.action(for: resting) == .stopBreak)
}

@Test func stopBreakWhileWorkingDoesNothing() {
    // There's no break to stop, and the menu doesn't offer to.
    #expect(RemoteCommand.stopBreak.action(for: working) == nil)
}

@Test func restartTimerIsAlwaysOffered() {
    // It resets a work interval or a break, and ends a pause.
    #expect(RemoteCommand.restartTimer.action(for: working) == .restartTimer)
    #expect(RemoteCommand.restartTimer.action(for: resting) == .restartTimer)
    #expect(RemoteCommand.restartTimer.action(for: paused) == .restartTimer)
}

@Test func settingsAreAlwaysOffered() {
    #expect(RemoteCommand.openSettings.action(for: resting) == .openSettings)
}

@Test func snoozeBreakSnoozesARunningBreak() {
    #expect(RemoteCommand.snoozeBreak.action(for: resting) == .snoozeBreak)
}

@Test func snoozeBreakWhileWorkingDoesNothing() {
    // There's no break to snooze, and the menu doesn't offer to.
    #expect(RemoteCommand.snoozeBreak.action(for: working) == nil)
    // A snooze that's running is no break either.
    var snoozed = resting
    snoozed.snoozeBreak(at: 1)
    #expect(RemoteCommand.snoozeBreak.action(for: snoozed) == nil)
}

@Test func addTimeIsOfferedWhileWorkingAndDuringABreak() {
    #expect(RemoteCommand.addTime(minutes: 1).action(for: working) == .moveCountdown(by: 60))
    // It makes the break a minute longer, as the banner's + button does.
    #expect(RemoteCommand.addTime(minutes: 1).action(for: resting) == .moveCountdown(by: 60))
}

@Test func addingAMinuteAt99Minutes59SecondsDoesNothing() {
    // The menu greys out + there, as 99:59 is the longest length that Settings takes.
    let longest = BreakTimer(workDuration: 99 * 60 + 59, breakDuration: 20, now: 0)
    #expect(RemoteCommand.addTime(minutes: 1).action(for: longest) == nil)
}

@Test func addTimeIsOfferedOnlyIfAllOfItFits() {
    let timer = BreakTimer(workDuration: 90 * 60 + 59, breakDuration: 20, now: 0)
    // 9 minutes take the 90:59 left to 99:59, the furthest the countdown goes.
    #expect(RemoteCommand.addTime(minutes: 9).action(for: timer) == .moveCountdown(by: 540))
    // 10 would go past it, and the link doesn't add the 9 that fit instead.
    #expect(RemoteCommand.addTime(minutes: 10).action(for: timer) == nil)
}

@Test func addTimeDuringABreakIsOfferedOnlyIfTheBreaksLengthStaysWithin99Minutes59Seconds() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 90 * 60, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 10 * 60, activity: .active)
    // 80:00 of the 90-minute break are left. 10 more minutes would leave 90:00, but make the break 100:00 long,
    // which restarting it would start over at.
    #expect(RemoteCommand.addTime(minutes: 10).action(for: timer) == nil)
    // 9 make it 99:00 long.
    #expect(RemoteCommand.addTime(minutes: 9).action(for: timer) == .moveCountdown(by: 540))
}

@Test func theActionMovesTheCountdownByTheLinksMinutes() throws {
    // 20 minutes of work are left, so 5 can be added or taken.
    #expect(try command("bradipo://remove-time?minutes=5").action(for: working) == .moveCountdown(by: -300))
    #expect(try command("bradipo://add-time?minutes=5").action(for: working) == .moveCountdown(by: 300))
}

@Test func minutesThatNoLinkCanAskForDoNothing() {
    // The commands are public, so code can make them with any number, which mustn't move the countdown the wrong way.
    #expect(RemoteCommand.addTime(minutes: 0).action(for: working) == nil)
    #expect(RemoteCommand.addTime(minutes: -1).action(for: working) == nil)
    #expect(RemoteCommand.removeTime(minutes: -1).action(for: working) == nil)
    #expect(RemoteCommand.removeTime(minutes: 100).action(for: working) == nil)
    #expect(RemoteCommand.addTime(minutes: .max).action(for: working) == nil)
}

@Test func removingAMinuteWithAMinuteOrLessToGoDoesNothing() {
    // Taking a minute would end the 20-second break, so the menu and the banner grey out −.
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: resting) == nil)
}

@Test func withUnderAMinuteOfWorkLeftOnlyAddTimeIsOffered() {
    var timer = working
    timer.tick(at: 20 * 60 - 30, activity: .active)
    // Taking a minute from the 30 seconds left would start the break, so the menu greys out − but not +.
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: timer) == nil)
    #expect(RemoteCommand.addTime(minutes: 1).action(for: timer) == .moveCountdown(by: 60))
}

@Test func removingAMinuteDuringABreakNeedsMoreThanAMinuteLeft() {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    timer.tick(at: 59, activity: .active)
    // With 1:01 of the 2-minute break left, taking a minute leaves a second of it.
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: timer) == .moveCountdown(by: -60))
    timer.tick(at: 60, activity: .active)
    // With 1:00 left, it would end the break.
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: timer) == nil)
}

@Test func removeTimeNeedsMoreTimeLeftThanItRemoves() {
    var timer = working
    timer.tick(at: 20 * 60 - 301, activity: .active)
    // With 5:01 of work left, taking 5 minutes leaves a second of it.
    #expect(RemoteCommand.removeTime(minutes: 5).action(for: timer) == .moveCountdown(by: -300))
    timer.tick(at: 20 * 60 - 300, activity: .active)
    // With 5:00 left, it would start the break. The link doesn't take the 4 minutes that fit instead.
    #expect(RemoteCommand.removeTime(minutes: 5).action(for: timer) == nil)
    #expect(RemoteCommand.removeTime(minutes: 4).action(for: timer) == .moveCountdown(by: -240))
}

@Test func removeTimeCanTake99MinutesAtOnce() {
    // With 99:59 left, the most the countdown shows, taking the most a link can ask for leaves 0:59.
    let longest = BreakTimer(workDuration: 99 * 60 + 59, breakDuration: 20, now: 0)
    #expect(RemoteCommand.removeTime(minutes: 99).action(for: longest) == .moveCountdown(by: -5940))
}

@Test func bothTimeLinksWorkWhileRemindersArePaused() {
    // Unlike taking a break, which the menu greys out then, the countdown moves and waits at its new time.
    #expect(RemoteCommand.addTime(minutes: 1).action(for: paused) == .moveCountdown(by: 60))
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: paused) == .moveCountdown(by: -60))
}

@Test func neitherTimeLinkWorksWhileTheMacIsAway() {
    // The return can start the countdown over at the full work interval, which would undo the move, so the menu greys
    // out both buttons.
    var away = working
    away.tick(at: 60, activity: .unavailable)
    #expect(RemoteCommand.addTime(minutes: 1).action(for: away) == nil)
    #expect(RemoteCommand.removeTime(minutes: 1).action(for: away) == nil)
}
