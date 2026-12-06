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

@Test func aSavedLengthThatCanBeOffIsHeldBetweenOffAnd99Minutes59Seconds() {
    // The grace period after a hold saves 0 for Off, which a work interval, a break or a snooze can't be.
    #expect(ScheduleLimits.seconds(0, canBeOff: true) == 0)
    // A negative length, which only an edit by hand saves, is Off too.
    #expect(ScheduleLimits.seconds(-20, canBeOff: true) == 0)
    #expect(ScheduleLimits.seconds(1, canBeOff: true) == 1)
    #expect(ScheduleLimits.seconds(5999, canBeOff: true) == 5999)
    #expect(ScheduleLimits.seconds(6000, canBeOff: true) == 5999)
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
