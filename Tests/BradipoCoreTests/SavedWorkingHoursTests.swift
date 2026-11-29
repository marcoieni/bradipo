import BradipoCore
import Foundation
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

@Test func theOldHoursBecomeABlockOnEachOfTheirDays() {
    let hours = WorkingHours(migratingStart: 8 * 60, end: 16 * 60, days: DaysOfWeek([.monday, .wednesday]).rawValue)
    #expect(hours == WorkingHours([2: [Block(start: 8 * 60, end: 16 * 60)], 4: [Block(start: 8 * 60, end: 16 * 60)]]))
}

@Test func oldValuesThatWereNeverSavedKeepTheirDefaults() {
    // Someone who only changed when the hours start had them end at 17:00 from Monday to Friday.
    #expect(WorkingHours(migratingStart: 10 * 60, end: nil, days: nil)
        == WorkingHours(start: 10 * 60, end: 17 * 60, days: .mondayToFriday))
    // Someone who only chose the days had them from 9:00 to 17:00.
    #expect(WorkingHours(migratingStart: nil, end: nil, days: DaysOfWeek.saturday.rawValue)
        == WorkingHours([7: [Block(start: 9 * 60, end: 17 * 60)]]))
}

@Test func oldValuesEditedByHandAreReadAsTheyWereThen() {
    // Times out of range moved into the day, and without a day the hours applied from Monday to Friday.
    #expect(WorkingHours(migratingStart: -60, end: 2000, days: 0)
        == WorkingHours(start: 0, end: 23 * 60 + 59, days: .mondayToFriday))
    // A bit past Saturday's stood for no day.
    #expect(WorkingHours(migratingStart: nil, end: nil, days: DaysOfWeek.sunday.rawValue | 1 << 9)
        == WorkingHours([1: [Block(start: 9 * 60, end: 17 * 60)]]))
}

/// Defaults of a test's own, whose old hours move to the key that the app uses unless the test names another. A suite
/// among the preferences leaves an empty file behind even once its domain is removed, so these are named by a path in
/// a temporary folder, which keeps their file there instead. The folder goes with them.
private final class TemporaryDefaults {
    let folder = FileManager.default.temporaryDirectory.appending(path: "bradipo-tests-\(UUID().uuidString)")
    let domain: String
    let defaults: UserDefaults

    init() {
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        domain = folder.appending(path: "defaults").path
        defaults = UserDefaults(suiteName: domain)!
    }

    deinit {
        defaults.removePersistentDomain(forName: domain)
        // The file is written in the background, which can come after deleting it, but can't bring back its folder.
        try? FileManager.default.removeItem(at: folder)
    }

    /// What's saved, without the defaults registered in the process, which every suite shares.
    var saved: [String: Any] {
        defaults.persistentDomain(forName: domain) ?? [:]
    }

    func migrate(to key: String = "workingHours") {
        defaults.migrateWorkingHours(savedIn: domain, to: key)
    }
}

@Test func theOldHoursMoveToTheNewKey() {
    let preferences = TemporaryDefaults()
    preferences.defaults.set(8 * 60, forKey: "workingHoursStart")
    preferences.defaults.set(16 * 60, forKey: "workingHoursEnd")
    preferences.defaults.set(DaysOfWeek([.monday, .wednesday]).rawValue, forKey: "workingDays")
    preferences.migrate()
    #expect(preferences.saved["workingHours"] as? String == "[[],[[480,960]],[],[[480,960]],[],[],[]]")
    // The old keys are gone.
    #expect(Array(preferences.saved.keys) == ["workingHours"])
}

@Test func oldHoursWithOnlySomeKeysSavedMove() {
    // Someone who changed when the hours start and chose Saturday, but kept their end at 17:00.
    let preferences = TemporaryDefaults()
    preferences.defaults.set(10 * 60, forKey: "workingHoursStart")
    preferences.defaults.set(DaysOfWeek.saturday.rawValue, forKey: "workingDays")
    preferences.migrate()
    #expect(preferences.saved["workingHours"] as? String == "[[],[],[],[],[],[],[[600,1020]]]")
    #expect(Array(preferences.saved.keys) == ["workingHours"])
}

@Test func oldHoursSavedAsTextMove() {
    // `defaults write` saves a number as text without `-int`, and bradipo read that text as the number.
    let preferences = TemporaryDefaults()
    preferences.defaults.set("600", forKey: "workingHoursStart")
    preferences.migrate()
    #expect(preferences.saved["workingHours"] as? String
        == "[[],[[600,1020]],[[600,1020]],[[600,1020]],[[600,1020]],[[600,1020]],[]]")
}

@Test func hoursAlreadySavedUnderTheNewKeyStay() {
    // A version from before the blocks, run after the new hours were saved, can save old ones again.
    let preferences = TemporaryDefaults()
    preferences.defaults.set("[[],[],[],[],[[600,720]],[],[]]", forKey: "workingHours")
    preferences.defaults.set(8 * 60, forKey: "workingHoursStart")
    preferences.migrate()
    #expect(preferences.saved["workingHours"] as? String == "[[],[],[],[],[[600,720]],[],[]]")
    // The old hours are left as well, since only that version reads them.
    #expect(preferences.saved["workingHoursStart"] as? Int == 8 * 60)
}

@Test func onlySavedOldHoursMove() {
    // Defaults also find values that they didn't save, such as one that a launch argument like
    // `-workingHoursStart 480` sets for that launch only, so such a value mustn't save hours where there are none, or
    // mix into those that are saved. The arguments are the whole process's, so a suite that these defaults look in
    // after what they saved holds the value instead.
    let elsewhere = TemporaryDefaults()
    elsewhere.defaults.set(8 * 60, forKey: "workingHoursStart")

    let nothingSaved = TemporaryDefaults()
    nothingSaved.defaults.addSuite(named: elsewhere.domain)
    // Like the app's defaults with the argument, these find the value, so the migration has to tell it apart from
    // what's saved.
    #expect(nothingSaved.defaults.integer(forKey: "workingHoursStart") == 8 * 60)
    nothingSaved.migrate()
    #expect(nothingSaved.saved.isEmpty)

    let endSaved = TemporaryDefaults()
    endSaved.defaults.addSuite(named: elsewhere.domain)
    endSaved.defaults.set(16 * 60, forKey: "workingHoursEnd")
    endSaved.migrate()
    // The hours start at 9:00, as a start that was never saved did, not at the 8:00 found elsewhere.
    #expect(endSaved.saved["workingHours"] as? String
        == "[[],[[540,960]],[[540,960]],[[540,960]],[[540,960]],[[540,960]],[]]")
}

@Test func withoutOldHoursNothingIsSaved() {
    // A new install keeps to the registered default, rather than saving it.
    let preferences = TemporaryDefaults()
    preferences.migrate()
    #expect(preferences.saved.isEmpty)
}

@Test func theOldHoursMoveAfterTheDefaultsAreRegistered() {
    // A registered default makes `object(forKey:)` find the new key, as if it were saved, which would leave the old
    // hours where they are. It's registered for the whole process, so under a key that no other test uses.
    let key = "workingHoursRegisteredByThisTest"
    let preferences = TemporaryDefaults()
    preferences.defaults.register(defaults: [key: WorkingHours.default.rawValue])
    preferences.defaults.set(8 * 60, forKey: "workingHoursStart")
    preferences.migrate(to: key)
    #expect(preferences.saved[key] as? String
        == "[[],[[480,1020]],[[480,1020]],[[480,1020]],[[480,1020]],[[480,1020]],[]]")
}
