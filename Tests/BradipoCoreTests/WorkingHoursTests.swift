import BradipoCore
import Foundation
import Testing

func calendar(in timeZone: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: timeZone)!
    return calendar
}

/// In 2026, Rome's clocks go forward an hour on Sunday 29 March at 2:00, and back on Sunday 25 October at 3:00.
let rome = calendar(in: "Europe/Rome")

/// A moment written with its offset from UTC, which tells apart the two 2:30s on the night the clocks go back.
func moment(_ text: String) -> Date {
    try! Date(text, strategy: .iso8601)
}

private typealias Block = WorkingHours.Block

/// 30 November 2026 is a Monday.
private let nineToFive = WorkingHours(start: 9 * 60, end: 17 * 60, days: .mondayToFriday)

@Test func hoursIncludeTheirStartButNotTheirEnd() {
    #expect(!nineToFive.contains(moment("2026-11-30T08:59:59+01:00"), in: rome))
    #expect(nineToFive.contains(moment("2026-11-30T09:00:00+01:00"), in: rome))
    #expect(nineToFive.contains(moment("2026-11-30T16:59:59+01:00"), in: rome))
    #expect(!nineToFive.contains(moment("2026-11-30T17:00:00+01:00"), in: rome))
}

@Test func aDayThatIsNotChosenHasNoHours() {
    // Saturday at noon.
    #expect(!nineToFive.contains(moment("2026-12-05T12:00:00+01:00"), in: rome))
}

@Test func theNextBoundaryIsTheEndDuringTheHoursAndTheStartOutsideThem() {
    #expect(nineToFive.nextBoundary(after: moment("2026-11-30T07:00:00+01:00"), in: rome)
        == moment("2026-11-30T09:00:00+01:00"))
    // A moment at the start is already in the hours.
    #expect(nineToFive.nextBoundary(after: moment("2026-11-30T09:00:00+01:00"), in: rome)
        == moment("2026-11-30T17:00:00+01:00"))
    #expect(nineToFive.nextBoundary(after: moment("2026-11-30T17:00:00+01:00"), in: rome)
        == moment("2026-12-01T09:00:00+01:00"))
}

@Test func theNextStartSkipsTheDaysThatAreNotChosen() {
    // From Friday evening, the hours begin again on Monday.
    #expect(nineToFive.nextBoundary(after: moment("2026-12-04T17:00:00+01:00"), in: rome)
        == moment("2026-12-07T09:00:00+01:00"))
}

@Test func hoursOnASingleDayBeginAgainAWeekLater() {
    let mondays = WorkingHours(start: 9 * 60, end: 17 * 60, days: .monday)
    #expect(mondays.nextBoundary(after: moment("2026-11-30T18:00:00+01:00"), in: rome)
        == moment("2026-12-07T09:00:00+01:00"))
}

@Test func hoursThatEndBeforeTheyStartRunPastMidnight() {
    let fridayNights = WorkingHours(start: 22 * 60, end: 6 * 60, days: .friday)
    #expect(fridayNights.contains(moment("2026-12-04T23:00:00+01:00"), in: rome))
    // Early on Saturday is still in Friday's hours, though Saturday isn't chosen.
    #expect(fridayNights.contains(moment("2026-12-05T05:59:00+01:00"), in: rome))
    #expect(!fridayNights.contains(moment("2026-12-05T06:00:00+01:00"), in: rome))
    #expect(fridayNights.nextBoundary(after: moment("2026-12-04T23:00:00+01:00"), in: rome)
        == moment("2026-12-05T06:00:00+01:00"))
}

@Test func theDayOvernightHoursStartOnDecidesWhetherTheyApply() {
    let fridayNights = WorkingHours(start: 22 * 60, end: 6 * 60, days: .friday)
    // Early on Friday would be in Thursday's hours, and Thursday isn't chosen.
    #expect(!fridayNights.contains(moment("2026-12-04T05:00:00+01:00"), in: rome))
    #expect(fridayNights.nextBoundary(after: moment("2026-12-04T05:00:00+01:00"), in: rome)
        == moment("2026-12-04T22:00:00+01:00"))
    // Saturday night isn't in them either.
    #expect(!fridayNights.contains(moment("2026-12-05T23:00:00+01:00"), in: rome))
}

@Test func hoursThatEndAtMidnightEndWithTheirDay() {
    // An end of 0:00 is at or before any start, so it's the midnight after the start.
    let evenings = WorkingHours(start: 18 * 60, end: 0, days: .monday)
    #expect(evenings.contains(moment("2026-11-30T23:59:00+01:00"), in: rome))
    #expect(!evenings.contains(moment("2026-12-01T00:00:00+01:00"), in: rome))
}

@Test func equalTimesCoverWholeDays() {
    let weekdays = WorkingHours(start: 0, end: 0, days: .mondayToFriday)
    #expect(weekdays.contains(moment("2026-11-30T00:00:00+01:00"), in: rome))
    #expect(weekdays.contains(moment("2026-12-04T23:59:59+01:00"), in: rome))
    #expect(!weekdays.contains(moment("2026-12-05T00:00:00+01:00"), in: rome))
    // Monday's hours end as Tuesday's begin. Nothing changes at that boundary, but it's still the next one.
    #expect(weekdays.nextBoundary(after: moment("2026-11-30T10:00:00+01:00"), in: rome)
        == moment("2026-12-01T00:00:00+01:00"))
}

@Test func hoursThatBeganTheDayBeforeCanStillBeGoingOn() {
    // 24 hours from 9:00, so at 8:00 on Tuesday, Monday's hours have another hour to go.
    let weekdays = WorkingHours(start: 9 * 60, end: 9 * 60, days: .mondayToFriday)
    #expect(weekdays.contains(moment("2026-12-01T08:00:00+01:00"), in: rome))
    #expect(weekdays.nextBoundary(after: moment("2026-12-01T08:00:00+01:00"), in: rome)
        == moment("2026-12-01T09:00:00+01:00"))
}

@Test func aWeekWithoutBlocksHasNoHours() {
    let never = WorkingHours()
    #expect(!never.contains(moment("2026-11-30T10:00:00+01:00"), in: rome))
    #expect(never.nextBoundary(after: moment("2026-11-30T10:00:00+01:00"), in: rome) == nil)
}

/// Thursday from 8:00 to 13:00 and from 14:30 to 18:00, with a lunch break between.
private let splitThursday = WorkingHours([
    5: [Block(start: 8 * 60, end: 13 * 60), Block(start: 14 * 60 + 30, end: 18 * 60)],
])

@Test func aDayCanHaveTwoBlocksWithAGapBetweenThem() {
    #expect(splitThursday.contains(moment("2026-12-03T10:00:00+01:00"), in: rome))
    // The first block ends at 13:00, and the second doesn't start until 14:30.
    #expect(!splitThursday.contains(moment("2026-12-03T13:00:00+01:00"), in: rome))
    #expect(!splitThursday.contains(moment("2026-12-03T14:00:00+01:00"), in: rome))
    #expect(splitThursday.contains(moment("2026-12-03T14:30:00+01:00"), in: rome))
    #expect(splitThursday.contains(moment("2026-12-03T17:59:00+01:00"), in: rome))
    #expect(!splitThursday.contains(moment("2026-12-03T18:00:00+01:00"), in: rome))
}

@Test func theNextBoundaryWalksThroughASplitDay() {
    #expect(splitThursday.nextBoundary(after: moment("2026-12-03T10:00:00+01:00"), in: rome)
        == moment("2026-12-03T13:00:00+01:00"))
    // The menu says reminders are back then.
    #expect(splitThursday.nextBoundary(after: moment("2026-12-03T13:00:00+01:00"), in: rome)
        == moment("2026-12-03T14:30:00+01:00"))
    #expect(splitThursday.nextBoundary(after: moment("2026-12-03T14:30:00+01:00"), in: rome)
        == moment("2026-12-03T18:00:00+01:00"))
    // After the second block, the next hours are the first block a week later.
    #expect(splitThursday.nextBoundary(after: moment("2026-12-03T18:00:00+01:00"), in: rome)
        == moment("2026-12-10T08:00:00+01:00"))
}

@Test func theNextBoundaryCanComeFromTheLastBlockAdded() {
    let hours = WorkingHours([5: [
        Block(start: 14 * 60, end: 18 * 60), Block(start: 8 * 60, end: 12 * 60),
    ]])
    // On Thursday morning, the earlier block comes last in Settings.
    #expect(hours.nextBoundary(after: moment("2026-12-03T07:00:00+01:00"), in: rome)
        == moment("2026-12-03T08:00:00+01:00"))
}

@Test func eachDayHasItsOwnHours() {
    // Monday from 9:00 to 17:00, and Tuesday from 13:00 to 20:00.
    let hours = WorkingHours([
        2: [Block(start: 9 * 60, end: 17 * 60)],
        3: [Block(start: 13 * 60, end: 20 * 60)],
    ])
    #expect(hours.contains(moment("2026-11-30T10:00:00+01:00"), in: rome))
    #expect(!hours.contains(moment("2026-11-30T18:00:00+01:00"), in: rome))
    #expect(!hours.contains(moment("2026-12-01T10:00:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-12-01T18:00:00+01:00"), in: rome))
    #expect(hours.nextBoundary(after: moment("2026-11-30T17:00:00+01:00"), in: rome)
        == moment("2026-12-01T13:00:00+01:00"))
}

@Test func aDayWithoutBlocksIsADayOff() {
    var hours = WorkingHours.default
    // Wednesday.
    hours[weekday: 4] = []
    #expect(!hours.contains(moment("2026-12-02T12:00:00+01:00"), in: rome))
    // From Tuesday evening, the hours begin again on Thursday.
    #expect(hours.nextBoundary(after: moment("2026-12-01T17:00:00+01:00"), in: rome)
        == moment("2026-12-03T09:00:00+01:00"))
}

@Test func theNextDaysBlocksFollowAnOvernightBlock() {
    // Friday from 22:00 to 6:00, and Saturday from 10:00 to 14:00.
    let hours = WorkingHours([
        6: [Block(start: 22 * 60, end: 6 * 60)],
        7: [Block(start: 10 * 60, end: 14 * 60)],
    ])
    // Early on Saturday is in Friday's block.
    #expect(hours.contains(moment("2026-12-05T05:00:00+01:00"), in: rome))
    #expect(!hours.contains(moment("2026-12-05T08:00:00+01:00"), in: rome))
    #expect(hours.nextBoundary(after: moment("2026-12-05T06:00:00+01:00"), in: rome)
        == moment("2026-12-05T10:00:00+01:00"))
    #expect(hours.contains(moment("2026-12-05T11:00:00+01:00"), in: rome))
    // Saturday's own block doesn't run into the night.
    #expect(!hours.contains(moment("2026-12-05T23:00:00+01:00"), in: rome))
}

@Test func blocksOnNextDaysCanOverlapPastMidnight() {
    // Friday from 22:00 to 6:00, and Saturday from 5:00 to 9:00, so both run from 5:00 to 6:00 on Saturday.
    let hours = WorkingHours([6: [Block(start: 22 * 60, end: 6 * 60)], 7: [Block(start: 5 * 60, end: 9 * 60)]])
    #expect(!hours.contains(moment("2026-12-04T21:59:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-12-04T22:00:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-12-05T04:59:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-12-05T05:00:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-12-05T05:30:00+01:00"), in: rome))
    // From Friday night, Saturday's start comes before Friday's overnight end. Both are boundaries.
    #expect(hours.nextBoundary(after: moment("2026-12-04T23:00:00+01:00"), in: rome)
        == moment("2026-12-05T05:00:00+01:00"))
    #expect(hours.nextBoundary(after: moment("2026-12-05T04:59:00+01:00"), in: rome)
        == moment("2026-12-05T05:00:00+01:00"))
    #expect(hours.nextBoundary(after: moment("2026-12-05T05:00:00+01:00"), in: rome)
        == moment("2026-12-05T06:00:00+01:00"))
    // Once Friday's block ends, Saturday's goes on.
    #expect(hours.contains(moment("2026-12-05T06:00:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-12-05T08:59:00+01:00"), in: rome))
    #expect(!hours.contains(moment("2026-12-05T09:00:00+01:00"), in: rome))
}

@Test func outsideTheHoursTheNextBoundaryIsWhereABlockBegins() {
    // Friday from 8:00 to 13:00, and from 22:00 to 6:00 on Saturday. Thursday is a day off. Outside working hours, the
    // menu says reminders are back at the next boundary.
    let fridays = WorkingHours([6: [Block(start: 8 * 60, end: 13 * 60), Block(start: 22 * 60, end: 6 * 60)]])
    // At 3:00 on Friday, 6:00 comes sooner than 8:00, but Friday's night block ends at 6:00 on Saturday.
    #expect(!fridays.contains(moment("2026-12-04T03:00:00+01:00"), in: rome))
    #expect(fridays.nextBoundary(after: moment("2026-12-04T03:00:00+01:00"), in: rome)
        == moment("2026-12-04T08:00:00+01:00"))
    // Between the blocks, as during a lunch break.
    #expect(!fridays.contains(moment("2026-12-04T15:00:00+01:00"), in: rome))
    #expect(fridays.nextBoundary(after: moment("2026-12-04T15:00:00+01:00"), in: rome)
        == moment("2026-12-04T22:00:00+01:00"))
}

@Test func touchingBlocksActAsOne() {
    // Monday from 9:00 to 13:00 and from 13:00 to 17:00.
    let hours = WorkingHours([
        2: [Block(start: 9 * 60, end: 13 * 60), Block(start: 13 * 60, end: 17 * 60)],
    ])
    #expect(hours.contains(moment("2026-11-30T12:59:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-11-30T13:00:00+01:00"), in: rome))
    // Nothing changes at 13:00, but it's still the next boundary. The app wakes then to find the hours still on,
    // so the work interval goes on.
    #expect(hours.nextBoundary(after: moment("2026-11-30T10:00:00+01:00"), in: rome)
        == moment("2026-11-30T13:00:00+01:00"))
    #expect(hours.nextBoundary(after: moment("2026-11-30T13:00:00+01:00"), in: rome)
        == moment("2026-11-30T17:00:00+01:00"))
    // Before the hours, the next boundary is where they begin, as the menu says.
    #expect(hours.nextBoundary(after: moment("2026-11-30T08:00:00+01:00"), in: rome)
        == moment("2026-11-30T09:00:00+01:00"))
}

@Test func overlappingBlocksActAsOne() {
    // Monday from 9:00 to 13:00 and from 12:00 to 17:00.
    let hours = WorkingHours([
        2: [Block(start: 9 * 60, end: 13 * 60), Block(start: 12 * 60, end: 17 * 60)],
    ])
    #expect(hours.contains(moment("2026-11-30T12:30:00+01:00"), in: rome))
    // After the first block ends, the second goes on.
    #expect(hours.contains(moment("2026-11-30T13:00:00+01:00"), in: rome))
    #expect(!hours.contains(moment("2026-11-30T17:00:00+01:00"), in: rome))
    // The second block's start and the first one's end are boundaries where nothing changes.
    #expect(hours.nextBoundary(after: moment("2026-11-30T10:00:00+01:00"), in: rome)
        == moment("2026-11-30T12:00:00+01:00"))
    #expect(hours.nextBoundary(after: moment("2026-11-30T12:00:00+01:00"), in: rome)
        == moment("2026-11-30T13:00:00+01:00"))
    #expect(hours.nextBoundary(after: moment("2026-11-30T13:00:00+01:00"), in: rome)
        == moment("2026-11-30T17:00:00+01:00"))
    // Once they end, the hours are back a week later.
    #expect(hours.nextBoundary(after: moment("2026-11-30T17:00:00+01:00"), in: rome)
        == moment("2026-12-07T09:00:00+01:00"))
}

/// Monday to Friday from 22:00 to 6:00.
private let nightShift = WorkingHours(start: 22 * 60, end: 6 * 60, days: .mondayToFriday)

@Test func aNightShiftGoesOnIntoTheMorningAfterEachNight() {
    // Saturday has no blocks, but Friday's night goes on until 6:00 on it, and so do reminders.
    #expect(nightShift.endOfOvernightHours(on: 7) == 6 * 60)
    #expect(nightShift.contains(moment("2026-12-05T05:59:00+01:00"), in: rome))
    #expect(!nightShift.contains(moment("2026-12-05T06:00:00+01:00"), in: rome))
    // Tuesday has its own block in the evening, and Monday's night in the morning.
    #expect(nightShift.endOfOvernightHours(on: 3) == 6 * 60)
    // Sunday is a day off, so nothing goes on into Monday, and no block starts on Saturday, so nothing goes on into
    // Sunday.
    #expect(nightShift.endOfOvernightHours(on: 2) == nil)
    #expect(!nightShift.contains(moment("2026-11-30T05:00:00+01:00"), in: rome))
    #expect(nightShift.endOfOvernightHours(on: 1) == nil)
}

@Test func aDayWithoutBlocksSaysWhenTheHoursOfTheDayBeforeEnd() {
    let british = Locale(identifier: "en_GB")
    // Saturday, after Friday's night.
    #expect(nightShift.dayWithoutBlocksText(on: 7, locale: british) == "Until 06:00")
    // Sunday, as no block starts on Saturday to go on into it.
    #expect(nightShift.dayWithoutBlocksText(on: 1, locale: british) == "Day off")
}

@Test func theEndOfTheHoursOfTheDayBeforeIsOnTheClockOfTheLocale() {
    // A 12-hour clock in the US, whose formats put a narrow no-break space before AM.
    #expect(nightShift.dayWithoutBlocksText(on: 7, locale: Locale(identifier: "en_US")) == "Until 6:00\u{202F}AM")
    // The words around the time are in the locale's language too.
    #expect(nightShift.dayWithoutBlocksText(on: 7, locale: Locale(identifier: "de_DE")) == "Bis 06:00")
}

@Test func theEndOfTheHoursOfTheDayBeforeIsOnTheClockThatThePersonChose() {
    // German with the 12-hour clock chosen in System Settings, built the way `Locale.interface` keeps the person's
    // clock. German's own clock has 24 hours, so a fixed 24-hour format, or one that took the language's clock over
    // the person's, would say "Bis 06:35" instead. The minutes show that the time isn't rounded to the hour.
    var components = Locale.Components(locale: Locale(identifier: "de_DE"))
    components.hourCycle = .oneToTwelve
    let germanOnTwelveHours = Locale(components: components)
    let fridayNights = WorkingHours(start: 22 * 60, end: 6 * 60 + 35, days: .friday)
    #expect(fridayNights.dayWithoutBlocksText(on: 7, locale: germanOnTwelveHours) == "Bis 6:35\u{202F}AM")
}

@Test func hoursThatEndAtMidnightLeaveTheNextDayOff() {
    // An end of 0:00 is before the start, as in a block that runs past midnight, but nothing of it is left after.
    let mondayEvenings = WorkingHours(start: 22 * 60, end: 0, days: .monday)
    #expect(mondayEvenings.endOfOvernightHours(on: 3) == nil)
    #expect(mondayEvenings.dayWithoutBlocksText(on: 3, locale: Locale(identifier: "en_GB")) == "Day off")
    // Reminders agree: they come until the end of Monday, and not from the start of Tuesday.
    #expect(mondayEvenings.contains(moment("2026-12-07T23:59:00+01:00"), in: rome))
    #expect(!mondayEvenings.contains(moment("2026-12-08T00:00:00+01:00"), in: rome))
}

@Test func aWholeDayGoesOnIntoTheNextUntilTheTimeItStarted() {
    let fridaysFromNine = WorkingHours(start: 9 * 60, end: 9 * 60, days: .friday)
    #expect(fridaysFromNine.endOfOvernightHours(on: 7) == 9 * 60)
    #expect(fridaysFromNine.contains(moment("2026-12-05T08:59:00+01:00"), in: rome))
    #expect(!fridaysFromNine.contains(moment("2026-12-05T09:00:00+01:00"), in: rome))
    // From 0:00 to 0:00, the whole day is the day it starts on.
    let wholeFridays = WorkingHours(start: 0, end: 0, days: .friday)
    #expect(wholeFridays.endOfOvernightHours(on: 7) == nil)
    // Reminders come until the end of Friday, and not from the start of Saturday.
    #expect(wholeFridays.contains(moment("2026-12-04T23:59:00+01:00"), in: rome))
    #expect(!wholeFridays.contains(moment("2026-12-05T00:00:00+01:00"), in: rome))
}

@Test func onlyTheBlocksThatRunPastMidnightGoOnIntoTheNextDay() {
    // Friday from 8:00 to 12:00, from 13:00 to 17:00 and from 21:00 to 1:00. The day's blocks end later in the day
    // than the night's, but on Friday itself.
    let fridays = WorkingHours([6: [
        Block(start: 8 * 60, end: 12 * 60), Block(start: 13 * 60, end: 17 * 60), Block(start: 21 * 60, end: 60),
    ]])
    #expect(fridays.endOfOvernightHours(on: 7) == 60)
    // Reminders go on into Saturday until 1:00, when the night ends, and not until 17:00.
    #expect(fridays.contains(moment("2026-12-05T00:59:00+01:00"), in: rome))
    #expect(!fridays.contains(moment("2026-12-05T01:00:00+01:00"), in: rome))
}

@Test func overnightBlocksGoOnUntilTheLatestOfTheirEnds() {
    // Friday from 23:00 to 2:00, from 20:00 to 5:00 and from 22:00 to 3:00. The block that ends latest is neither
    // the first nor the last, so taking either of those would end the hours too early.
    let fridays = WorkingHours([6: [
        Block(start: 23 * 60, end: 2 * 60), Block(start: 20 * 60, end: 5 * 60), Block(start: 22 * 60, end: 3 * 60),
    ]])
    #expect(fridays.endOfOvernightHours(on: 7) == 5 * 60)
    #expect(fridays.contains(moment("2026-12-05T04:59:00+01:00"), in: rome))
    #expect(!fridays.contains(moment("2026-12-05T05:00:00+01:00"), in: rome))
}

@Test func saturdayNightGoesOnIntoSundayAcrossTheEndOfTheWeek() {
    // Saturday is weekday 7 and Sunday weekday 1. Where weeks start on Sunday, as in the US, Saturday's row is the
    // last and Sunday's the first, and Sunday still follows Saturday.
    let saturdayNights = WorkingHours(start: 22 * 60, end: 6 * 60, days: .saturday)
    #expect(saturdayNights.endOfOvernightHours(on: 1) == 6 * 60)
    #expect(saturdayNights.contains(moment("2026-12-06T05:59:00+01:00"), in: rome))
    // Saturday's night doesn't reach Monday.
    #expect(saturdayNights.endOfOvernightHours(on: 2) == nil)
}

@Test func sundayNightGoesOnIntoMondayWhereWeeksStartOnMonday() {
    // Where weeks start on Monday, as in Italy, Sunday's row is the last and Monday's the first.
    let sundayNights = WorkingHours(start: 22 * 60, end: 6 * 60, days: .sunday)
    #expect(sundayNights.endOfOvernightHours(on: 2) == 6 * 60)
    #expect(sundayNights.contains(moment("2026-12-07T05:59:00+01:00"), in: rome))
}

@Test func addingHoursToADayOffAddsNineToFive() {
    var hours = WorkingHours.default
    // Saturday.
    hours.addBlock(on: 7)
    #expect(hours[weekday: 7] == [Block(start: 9 * 60, end: 17 * 60)])
}

@Test func addedHoursStartAnHourAfterTheDaysLastBlockAndLastAnHour() {
    var hours = WorkingHours([5: [Block(start: 8 * 60, end: 13 * 60)]])
    hours.addBlock(on: 5)
    #expect(hours[weekday: 5]
        == [Block(start: 8 * 60, end: 13 * 60), Block(start: 14 * 60, end: 15 * 60)])
    // The block just added is now the day's last.
    hours.addBlock(on: 5)
    #expect(hours[weekday: 5].last == Block(start: 16 * 60, end: 17 * 60))
}

@Test func addedHoursFollowTheLastBlockInTheListRatherThanTheLatest() {
    // The afternoon block was added first. Settings lists the blocks in that order, with the add button beside
    // the last one, which is the one the new block follows.
    var hours = WorkingHours([
        5: [Block(start: 14 * 60, end: 18 * 60), Block(start: 8 * 60, end: 12 * 60)],
    ])
    hours.addBlock(on: 5)
    #expect(hours[weekday: 5].last == Block(start: 13 * 60, end: 14 * 60))
}

@Test func addedHoursGoRoundTheClockPastMidnight() {
    var hours = WorkingHours([6: [Block(start: 22 * 60, end: 23 * 60 + 30)]])
    hours.addBlock(on: 6)
    // An hour after 23:30, the clock shows 0:30, which is early on the block's own day.
    #expect(hours[weekday: 6].last == Block(start: 30, end: 90))
}

@Test func removingABlockKeepsTheDaysOthers() {
    var hours = WorkingHours([5: [Block(start: 8 * 60, end: 13 * 60), Block(start: 14 * 60, end: 18 * 60)]])
    hours.removeBlock(at: 0, on: 5)
    #expect(hours[weekday: 5] == [Block(start: 14 * 60, end: 18 * 60)])
}

@Test func removingABlockThatIsGoneRemovesNothing() {
    // Settings removes a block by its place in the day, and the hours can have changed since it showed them. Friday's
    // block means Thursday's isn't the week's last, so only the missing index keeps it.
    var hours = WorkingHours([5: [Block(start: 8 * 60, end: 13 * 60)], 6: [Block(start: 9 * 60, end: 17 * 60)]])
    hours.removeBlock(at: 1, on: 5)
    #expect(hours[weekday: 5] == [Block(start: 8 * 60, end: 13 * 60)])
    #expect(hours[weekday: 6] == [Block(start: 9 * 60, end: 17 * 60)])
}

@Test func theWeeksLastBlockStays() {
    // Hours without blocks would read back as the default, Monday to Friday from 9:00 to 17:00, in place of these
    // Saturday ones, and without a block reminders would never come back.
    var hours = WorkingHours([7: [Block(start: 10 * 60, end: 14 * 60)]])
    hours.removeBlock(at: 0, on: 7)
    #expect(hours[weekday: 7] == [Block(start: 10 * 60, end: 14 * 60)])
}

@Test func hoursAreAnHourShorterWhenTheClocksGoForward() {
    // The clock shows 4:00 two hours after 1:00, not three, so the end follows the clock rather than the hours
    // that pass.
    let sundayNight = WorkingHours(start: 1 * 60, end: 4 * 60, days: .sunday)
    #expect(sundayNight.nextBoundary(after: moment("2026-03-29T01:00:00+01:00"), in: rome)
        == moment("2026-03-29T04:00:00+02:00"))
    #expect(sundayNight.contains(moment("2026-03-29T03:30:00+02:00"), in: rome))
}

@Test func hoursThatStartAtASkippedTimeStartWhenTheClocksJumpPastIt() {
    // The clocks go from 1:59 to 3:00, so 2:30 never shows.
    let hours = WorkingHours(start: 2 * 60 + 30, end: 8 * 60, days: .sunday)
    #expect(!hours.contains(moment("2026-03-29T01:59:00+01:00"), in: rome))
    #expect(hours.contains(moment("2026-03-29T03:00:00+02:00"), in: rome))
    #expect(hours.nextBoundary(after: moment("2026-03-28T22:00:00+01:00"), in: rome)
        == moment("2026-03-29T03:00:00+02:00"))
}

@Test func overnightHoursFollowTheClocksIntoTheNextDay() {
    // From Saturday 22:00 to Sunday 6:00 the clocks go forward, so the end is 6:00 summer time.
    let saturdayNight = WorkingHours(start: 22 * 60, end: 6 * 60, days: .saturday)
    #expect(saturdayNight.nextBoundary(after: moment("2026-03-28T23:00:00+01:00"), in: rome)
        == moment("2026-03-29T06:00:00+02:00"))
}

@Test func hoursAreAnHourLongerWhenTheClocksGoBack() {
    // The clock shows 6:00 seven hours after midnight, as it shows 2:00 to 2:59 twice.
    let sundayNight = WorkingHours(start: 0, end: 6 * 60, days: .sunday)
    #expect(sundayNight.nextBoundary(after: moment("2026-10-25T00:00:00+02:00"), in: rome)
        == moment("2026-10-25T06:00:00+01:00"))
}

@Test func hoursThatStartAtARepeatedTimeStartTheFirstTime() {
    // 2:30 shows in summer time, then an hour later in winter time.
    let hours = WorkingHours(start: 2 * 60 + 30, end: 8 * 60, days: .sunday)
    #expect(hours.nextBoundary(after: moment("2026-10-25T00:00:00+02:00"), in: rome)
        == moment("2026-10-25T02:30:00+02:00"))
    // When the clocks go back, they show a time before the start again. The hours go on regardless.
    #expect(hours.contains(moment("2026-10-25T02:10:00+01:00"), in: rome))
    #expect(hours.nextBoundary(after: moment("2026-10-25T02:30:00+02:00"), in: rome)
        == moment("2026-10-25T08:00:00+01:00"))
}

@Test func hoursThatStartAtASkippedTimeStartTheSameDay() {
    // On Lord Howe Island the clocks go from 2:00 to 2:30 on Sunday 4 October 2026, so 2:15 never shows.
    // The hours start as the clocks jump, not at 2:15 the next day, which would also come after their end.
    let lordHowe = calendar(in: "Australia/Lord_Howe")
    let hours = WorkingHours(start: 2 * 60 + 15, end: 8 * 60, days: .sunday)
    #expect(hours.nextBoundary(after: moment("2026-10-03T22:00:00+10:30"), in: lordHowe)
        == moment("2026-10-04T02:30:00+11:00"))
    #expect(!hours.contains(moment("2026-10-04T01:59:00+10:30"), in: lordHowe))
    #expect(hours.contains(moment("2026-10-04T02:30:00+11:00"), in: lordHowe))
    #expect(hours.nextBoundary(after: moment("2026-10-04T02:30:00+11:00"), in: lordHowe)
        == moment("2026-10-04T08:00:00+11:00"))
}

@Test func hoursThatTheClocksSkipEntirelyDoNotHappen() {
    // Both 2:05 and 2:35 fall in the hour that Rome skips on 29 March, so that Sunday has no hours, and the next
    // ones are a week later.
    let hours = WorkingHours(start: 2 * 60 + 5, end: 2 * 60 + 35, days: .sunday)
    #expect(!hours.contains(moment("2026-03-29T03:00:00+02:00"), in: rome))
    #expect(hours.nextBoundary(after: moment("2026-03-28T22:00:00+01:00"), in: rome)
        == moment("2026-04-05T02:05:00+02:00"))
    // Just after the previous Sunday's block, the first boundary is on the last day of the search.
    #expect(hours.nextBoundary(after: moment("2026-03-22T02:35:00+01:00"), in: rome)
        == moment("2026-04-05T02:05:00+02:00"))
}

@Test func hoursThatStartAtASkippedMidnightStartWithTheDay() {
    // In Santiago, Sunday 6 September 2026 begins at 1:00, as the clocks go from 23:59 straight to 1:00.
    let santiago = calendar(in: "America/Santiago")
    let hours = WorkingHours(start: 0, end: 6 * 60, days: .sunday)
    #expect(hours.nextBoundary(after: moment("2026-09-05T23:00:00-04:00"), in: santiago)
        == moment("2026-09-06T01:00:00-03:00"))
}

@Test func hoursThatEndAtATimeTheDaySkipsEndAsTheClocksJump() {
    // In Nuuk, Saturday 27 March 2027 ends at 23:00, as the clocks jump from 22:59:59 to Sunday 0:00.
    // The evening still has hours, which end with the jump.
    let nuuk = calendar(in: "America/Nuuk")
    let hours = WorkingHours(start: 18 * 60, end: 23 * 60 + 30, days: .saturday)
    #expect(hours.contains(moment("2027-03-27T20:00:00-02:00"), in: nuuk))
    #expect(hours.nextBoundary(after: moment("2027-03-27T20:00:00-02:00"), in: nuuk)
        == moment("2027-03-28T00:00:00-01:00"))
}

@Test func hoursThatStartAtATimeTheDaySkipsStartWithTheNextDay() {
    // Nuuk's Saturday 27 March 2027 ends at 23:00, so 23:30 never shows that day. Saturday's hours still happen,
    // starting as the clocks jump into Sunday.
    let nuuk = calendar(in: "America/Nuuk")
    let hours = WorkingHours(start: 23 * 60 + 30, end: 6 * 60, days: .saturday)
    #expect(hours.nextBoundary(after: moment("2027-03-27T20:00:00-02:00"), in: nuuk)
        == moment("2027-03-28T00:00:00-01:00"))
    #expect(hours.contains(moment("2027-03-28T03:00:00-01:00"), in: nuuk))
}

@Test func hoursFollowAChangeOfStandardTime() {
    // On 1 May 2016, Caracas moved from UTC−4:30 to UTC−4:00, and its clocks went from 2:30 to 3:00. That's no
    // daylight saving time, yet 3:00 is the moment of the change, not half an hour later.
    let caracas = calendar(in: "America/Caracas")
    let hours = WorkingHours(start: 3 * 60, end: 8 * 60, days: .sunday)
    #expect(hours.nextBoundary(after: moment("2016-05-01T00:00:00-04:30"), in: caracas)
        == moment("2016-05-01T03:00:00-04:00"))
}
