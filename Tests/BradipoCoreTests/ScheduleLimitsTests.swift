import BradipoCore
import Testing

@Test func aSavedLengthIsHeldBetweenOneSecondAnd99Minutes59Seconds() {
    #expect(ScheduleLimits.seconds(-20) == 1)
    #expect(ScheduleLimits.seconds(0) == 1)
    #expect(ScheduleLimits.seconds(1) == 1)
    #expect(ScheduleLimits.seconds(20 * 60) == 20 * 60)
    #expect(ScheduleLimits.seconds(5999) == 5999)
    #expect(ScheduleLimits.seconds(6000) == 5999)
}

@Test func atLeastOneShortBreakComesBeforeALongOne() {
    #expect(ScheduleLimits.shortBreaks(-1) == 1)
    #expect(ScheduleLimits.shortBreaks(0) == 1)
    #expect(ScheduleLimits.shortBreaks(1) == 1)
    #expect(ScheduleLimits.shortBreaks(12) == 12)
}

@Test func aSavedTimeOfDayIsHeldBetweenMidnightAnd23h59() {
    #expect(ScheduleLimits.timeOfDay(-1) == 0)
    #expect(ScheduleLimits.timeOfDay(0) == 0)
    #expect(ScheduleLimits.timeOfDay(9 * 60) == 9 * 60)
    #expect(ScheduleLimits.timeOfDay(23 * 60 + 59) == 23 * 60 + 59)
    // Midnight at the end of the day is a time of the next day.
    #expect(ScheduleLimits.timeOfDay(24 * 60) == 23 * 60 + 59)
}

@Test func savedWorkingDaysKeepOnlyTheDaysOfTheWeek() {
    #expect(ScheduleLimits.workingDays(DaysOfWeek.mondayToFriday.rawValue) == .mondayToFriday)
    #expect(ScheduleLimits.workingDays(DaysOfWeek([.saturday, .sunday]).rawValue) == [.saturday, .sunday])
    // The bit after Saturday's names no day.
    #expect(ScheduleLimits.workingDays(DaysOfWeek.monday.rawValue | 1 << 7) == .monday)
    // -1 has every bit set, Sunday's to Saturday's among them.
    #expect(ScheduleLimits.workingDays(-1) == .everyDay)
}

@Test func withoutAWorkingDayTheDefaultDaysComeBack() {
    #expect(ScheduleLimits.workingDays(0) == .mondayToFriday)
    // Bits that name no day leave no day either.
    #expect(ScheduleLimits.workingDays(1 << 7) == .mondayToFriday)
}
