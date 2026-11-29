import BradipoCore
import Foundation
import Testing

/// 30 November 2026 is a Monday.
private let mondayAfternoon = moment("2026-11-30T14:00:00+01:00")

@Test func aMomentLaterTheSameDayNeedsNoDay() {
    #expect(RelativeDay(of: moment("2026-11-30T15:30:00+01:00"), from: mondayAfternoon, in: rome) == .today)
    #expect(RelativeDay(of: moment("2026-11-30T23:59:59+01:00"), from: mondayAfternoon, in: rome) == .today)
}

@Test func theNextDayIsTomorrowHoweverSoonItComes() {
    #expect(RelativeDay(of: moment("2026-12-01T00:00:00+01:00"), from: mondayAfternoon, in: rome) == .tomorrow)
    #expect(RelativeDay(of: moment("2026-12-01T23:59:59+01:00"), from: mondayAfternoon, in: rome) == .tomorrow)
    // Two minutes away, but across midnight.
    #expect(RelativeDay(of: moment("2026-12-01T00:01:00+01:00"), from: moment("2026-11-30T23:59:00+01:00"), in: rome)
        == .tomorrow)
}

@Test func aDayTwoToSixDaysAheadGoesByItsWeekday() {
    // Wednesday, the day after tomorrow.
    #expect(RelativeDay(of: moment("2026-12-02T00:00:00+01:00"), from: mondayAfternoon, in: rome) == .weekday)
    // Sunday, the last day before the weekdays come around again.
    #expect(RelativeDay(of: moment("2026-12-06T23:59:59+01:00"), from: mondayAfternoon, in: rome) == .weekday)
}

@Test func aDayAWeekOrMoreAheadGoesByItsDate() {
    // The next Monday, from its first moment: on a Monday, "Monday at 9:00" would read as today. That goes for
    // its morning too, though it's less than seven times 24 hours away.
    #expect(RelativeDay(of: moment("2026-12-07T00:00:00+01:00"), from: mondayAfternoon, in: rome)
        == .date(withYear: false))
    #expect(RelativeDay(of: moment("2026-12-07T13:59:59+01:00"), from: mondayAfternoon, in: rome)
        == .date(withYear: false))
    // The Tuesday after next, which "Tuesday" would put a week too early.
    #expect(RelativeDay(of: moment("2026-12-08T09:00:00+01:00"), from: mondayAfternoon, in: rome)
        == .date(withYear: false))
    #expect(RelativeDay(of: moment("2026-12-31T23:59:59+01:00"), from: mondayAfternoon, in: rome)
        == .date(withYear: false))
}

@Test func aDateInAnotherYearNeedsItsYear() {
    #expect(RelativeDay(of: moment("2027-01-01T00:00:00+01:00"), from: mondayAfternoon, in: rome)
        == .date(withYear: true))
    // Less than a week into the next year, the weekday is still enough.
    #expect(RelativeDay(of: moment("2027-01-02T09:00:00+01:00"), from: moment("2026-12-30T09:00:00+01:00"), in: rome)
        == .weekday)
}

@Test func theDayFollowsTheCalendarsTimeZone() {
    // 23:30 on Monday in Rome is 7:30 on Tuesday in Tokyo. Half an hour later it's Tuesday in Rome too, which
    // makes that moment tomorrow in Rome and later the same day in Tokyo.
    let mondayNight = moment("2026-11-30T23:30:00+01:00")
    let end = moment("2026-12-01T00:00:00+01:00")
    #expect(RelativeDay(of: end, from: mondayNight, in: rome) == .tomorrow)
    #expect(RelativeDay(of: end, from: mondayNight, in: calendar(in: "Asia/Tokyo")) == .today)
}

@Test func theSameWeekdayGoesByItsDateAcrossAClockChange() {
    // Rome's clocks go forward on Sunday 29 March 2026, from 2:00 to 3:00. A week after 2:45 on the Sunday before,
    // the clock skips 2:45 and shows 3:45, so 3:15 comes less than a week of clock time later. It's still the
    // next Sunday, which "Sunday" on a Sunday wouldn't say.
    #expect(RelativeDay(of: moment("2026-03-29T03:15:00+02:00"), from: moment("2026-03-22T02:45:00+01:00"), in: rome)
        == .date(withYear: false))
    // The Saturday before it is six days ahead, whatever the clocks do the night after.
    #expect(RelativeDay(of: moment("2026-03-28T23:59:59+01:00"), from: moment("2026-03-22T02:45:00+01:00"), in: rome)
        == .weekday)
}

@Test func tomorrowComesAfterADayThatStartsLate() {
    // In Santiago, Sunday 6 September 2026 begins at 1:00, as the clocks go from 23:59 straight to 1:00.
    // Monday begins 23 hours after Sunday does, which is less than a day later, and it's still tomorrow.
    let santiago = calendar(in: "America/Santiago")
    let sunday = moment("2026-09-06T01:30:00-03:00")
    #expect(RelativeDay(of: moment("2026-09-07T00:30:00-03:00"), from: sunday, in: santiago) == .tomorrow)
    // Sunday itself is tomorrow from Saturday, though its first hour is missing.
    #expect(RelativeDay(of: sunday, from: moment("2026-09-05T22:00:00-04:00"), in: santiago) == .tomorrow)
}

@Test func tomorrowComesBeforeADayThatEndsEarly() {
    // In Nuuk, Saturday 27 March 2027 ends at 23:00, as the clocks jump from 22:59:59 to Sunday 0:00. A day after
    // 23:30 on Friday is a time that Saturday skips, which the calendar turns into 0:30 on Sunday. Saturday is
    // still tomorrow, and Sunday isn't.
    let nuuk = calendar(in: "America/Nuuk")
    let fridayNight = moment("2027-03-26T23:30:00-02:00")
    #expect(RelativeDay(of: moment("2027-03-27T09:00:00-02:00"), from: fridayNight, in: nuuk) == .tomorrow)
    #expect(RelativeDay(of: moment("2027-03-28T09:00:00-01:00"), from: fridayNight, in: nuuk) == .weekday)
}

/// English as written in Britain, which orders day and month and keeps the clock as the README's examples do.
private let british = Locale(identifier: "en_GB")

@Test func aMomentLaterTheSameDayGoesByItsTimeAlone() {
    let when = DayAndTime(of: moment("2026-11-30T15:30:00+01:00"), from: mondayAfternoon, in: rome, locale: british)
    #expect(when.day == .today)
    #expect(when.time == "15:30")
}

@Test func aMomentJustPastAWholeMinuteHasItsSeconds() {
    // Half a second past 15:30, as a link with ".500" can ask for, isn't on the whole minute, so it has its seconds:
    // the clock shows 15:30:00 as the pause ends.
    let halfASecondIn = moment("2026-11-30T15:30:00+01:00").addingTimeInterval(0.5)
    #expect(DayAndTime(of: halfASecondIn, from: mondayAfternoon, in: rome, locale: british).time == "15:30:00")
}

@Test func aMomentAFractionShortOfMidnightKeepsItsDayAndItsSecond() {
    // A link's fraction of a second can have any number of digits. 23:59:59.9999999 is still 7 December, but
    // formatted as it is, it rounds up to "8 December" at "0:00:00".
    let when = DayAndTime(of: moment("2026-12-07T23:59:59.9999999+01:00"), from: mondayAfternoon, in: rome,
                          locale: british)
    #expect(when.day == .date("7 December"))
    #expect(when.time == "23:59:59")
}

@Test func aLaterDayGoesByTheWordsForHowFarItIs() {
    #expect(DayAndTime(of: moment("2026-12-01T09:00:00+01:00"), from: mondayAfternoon, in: rome, locale: british).day
        == .tomorrow)
    #expect(DayAndTime(of: moment("2026-12-02T09:00:00+01:00"), from: mondayAfternoon, in: rome, locale: british).day
        == .weekday("Wednesday"))
    #expect(DayAndTime(of: moment("2026-12-07T09:00:00+01:00"), from: mondayAfternoon, in: rome, locale: british).day
        == .date("7 December"))
    #expect(DayAndTime(of: moment("2027-01-01T09:00:00+01:00"), from: mondayAfternoon, in: rome, locale: british).day
        == .date("1 January 2027"))
}

@Test func theWordsForWhenFollowTheCalendarsTimeZone() {
    // Midnight in Rome is 8:00 in Tokyo. From 23:30 on Monday in Rome, which is 7:30 on Tuesday in Tokyo, it's
    // tomorrow in Rome and later the same day in Tokyo. A test machine in Rome's time zone would get Rome's words
    // right whatever zone they followed, so it takes Tokyo to tell.
    let mondayNight = moment("2026-11-30T23:30:00+01:00")
    let midnight = moment("2026-12-01T00:00:00+01:00")
    let inRome = DayAndTime(of: midnight, from: mondayNight, in: rome, locale: british)
    #expect(inRome.day == .tomorrow)
    #expect(inRome.time == "0:00")
    let inTokyo = DayAndTime(of: midnight, from: mondayNight, in: calendar(in: "Asia/Tokyo"), locale: british)
    #expect(inTokyo.day == .today)
    #expect(inTokyo.time == "8:00")
    // 23:30 on Wednesday in Rome is already Thursday in Tokyo.
    #expect(DayAndTime(of: moment("2026-12-02T23:30:00+01:00"), from: mondayAfternoon, in: calendar(in: "Asia/Tokyo"),
                       locale: british).day == .weekday("Thursday"))
}

@Test func theWordsForWhenFollowTheCalendarsYears() {
    // The Buddhist calendar counts 543 years more than the Gregorian one.
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = rome.timeZone
    #expect(DayAndTime(of: moment("2027-01-01T09:00:00+01:00"), from: mondayAfternoon, in: buddhist, locale: british)
        .day == .date("1 January 2570 BE"))
}
