import BradipoCore
import Testing

private typealias Block = WorkingHours.Block

@Test func theDefaultIsSavedAsSevenDaysFromSunday() {
    // Settings and the app read this text from the preferences, so it has to stay readable across versions.
    #expect(WorkingHours.default.rawValue == "[[],[[540,1020]],[[540,1020]],[[540,1020]],[[540,1020]],[[540,1020]],[]]")
}

@Test func savedHoursReadBackTheSame() {
    // Thursday split by a lunch break, Friday night, and the weekend off.
    let nineToFive = [Block(start: 9 * 60, end: 17 * 60)]
    let thursday = [Block(start: 8 * 60, end: 13 * 60), Block(start: 14 * 60 + 30, end: 18 * 60)]
    let fridayNight = [Block(start: 22 * 60, end: 6 * 60)]
    let hours = WorkingHours([2: nineToFive, 3: nineToFive, 4: nineToFive, 5: thursday, 6: fridayNight])
    let read = WorkingHours(rawValue: hours.rawValue)
    // Each day is compared on its own: `==` on hours compares their raw values, with the standard library's `==`
    // for `RawRepresentable`, so it would pass even if saving left out a block.
    #expect(read[weekday: 1] == [])
    #expect(read[weekday: 2] == nineToFive)
    #expect(read[weekday: 3] == nineToFive)
    #expect(read[weekday: 4] == nineToFive)
    #expect(read[weekday: 5] == thursday)
    #expect(read[weekday: 6] == fridayNight)
    #expect(read[weekday: 7] == [])
}

@Test func savedBlocksKeepTheirOrder() {
    // Settings lists a day's blocks in the order they were added, and adds the next one after the last. Here
    // Thursday's afternoon block came before its morning one. Reading and saving are checked apart, since hours that
    // reversed the blocks both ways would still read back the same.
    let saved = "[[],[],[],[],[[870,1080],[480,780]],[],[]]"
    let thursday = [Block(start: 14 * 60 + 30, end: 18 * 60), Block(start: 8 * 60, end: 13 * 60)]
    #expect(WorkingHours(rawValue: saved)[weekday: 5] == thursday)
    #expect(WorkingHours([5: thursday]).rawValue == saved)
}

@Test func textThatIsNotAWeekReadsAsTheDefault() {
    // Without a block, reminders would never come back.
    #expect(WorkingHours(rawValue: "") == .default)
    #expect(WorkingHours(rawValue: "9:00-17:00") == .default)
    #expect(WorkingHours(rawValue: #"{"2": [[540, 1020]]}"#) == .default)
}

@Test func aWeekWithoutBlocksReadsAsTheDefault() {
    #expect(WorkingHours(rawValue: "[[],[],[],[],[],[],[]]") == .default)
}

@Test func booleansInSavedHoursAreNotMinutes() {
    // Reading true and false as 1 and 0 would create a nearly day-long Sunday shift.
    #expect(WorkingHours(rawValue: "[[[true,false]]]") == .default)
    let mixed = WorkingHours(rawValue: "[[],[[0,1],[true,90],[540,false]]]")
    #expect(mixed[weekday: 2] == [Block(start: 0, end: 1)])
}

@Test func savedTimesOutOfRangeMoveIntoTheDay() {
    // Monday from before its midnight to after the next one.
    #expect(WorkingHours(rawValue: "[[],[[-30,1500]]]")[weekday: 2] == [Block(start: 0, end: 23 * 60 + 59)])
}

@Test func whatIsNotABlockIsLeftOut() {
    // Monday has a block with one time, one with three, one with a fraction of a minute, and some text, around a
    // block that's fine. Tuesday is text rather than a list of blocks.
    let hours = WorkingHours(rawValue: #"""
        [[],[[540],[540,1020,0],[540.5,1020],"9:00",[600,720]],"9:00-17:00",[[600,720]]]
        """#)
    #expect(hours[weekday: 2] == [Block(start: 600, end: 720)])
    #expect(hours[weekday: 3] == [])
    // Wednesday keeps its place after Tuesday's text.
    #expect(hours[weekday: 4] == [Block(start: 600, end: 720)])
}

@Test func daysAfterTheSeventhAreLeftOut() {
    let hours = WorkingHours(rawValue: "[[],[],[],[],[],[],[[600,720]],[[600,720]]]")
    #expect(hours == WorkingHours([7: [Block(start: 600, end: 720)]]))
}

@Test func fewerThanSevenDaysLeaveTheRestOff() {
    #expect(WorkingHours(rawValue: "[[],[[600,720]]]") == WorkingHours([2: [Block(start: 600, end: 720)]]))
}
