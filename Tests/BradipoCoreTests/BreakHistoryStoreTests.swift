import BradipoCore
import Foundation
import Observation
import Testing
@testable import bradipo

extension BreakHistoryStore {
    /// Makes one change to `timer` and records it, as the app does with its own timer.
    func record(_ timer: inout BreakTimer, at date: Date, _ change: (inout BreakTimer) -> Void) {
        let old = timer
        change(&timer)
        record(from: old, to: timer, at: date)
    }

    /// Records a short break that comes due at `start` and runs its full length, a second.
    func recordBreak(at start: Date) {
        var timer = BreakTimer(workDuration: 20, breakDuration: 1, now: 0)
        record(&timer, at: start) { $0.tick(at: 20, activity: .active) }
        record(&timer, at: start.addingTimeInterval(1)) { $0.tick(at: 21, activity: .active) }
    }
}

/// 9:00 on Monday 30 November 2026 in Rome.
private let nine = moment("2026-11-30T09:00:00+01:00")

/// A store for `defaults`, as made at launch, with a notification center of its own, so a test's notifications don't
/// reach other tests. Its days are those of Rome, and its wall clock says `now`, by default 9:00 on 30 November, around
/// which the tests record their breaks, so it doesn't leave them out as old, whatever the date the tests run on.
@MainActor private func launch(with defaults: UserDefaults, notifications: NotificationCenter = NotificationCenter(),
                               now: @escaping () -> Date = { nine }) -> BreakHistoryStore {
    BreakHistoryStore(defaults: defaults, notifications: notifications, calendar: rome, now: now)
}

@MainActor @Test func aBreakThatEndsIsSavedForTheNextLaunch() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let store = launch(with: defaults)
    #expect(store.history.entries.isEmpty)
    #expect(!store.hasSavedData)

    store.recordBreak(at: nine)
    let entry = BreakHistory.Entry(start: nine, end: nine.addingTimeInterval(1),
                                   outcome: .break(.short, started: .due, ended: .ranFullLength))
    #expect(store.history.entries == [entry])
    #expect(store.hasSavedData)
    #expect(launch(with: defaults).history.entries == [entry])
}

/// Counts the writes to a store's preferences.
@MainActor private final class Writes {
    var count = 0
}

@MainActor @Test func aBreakThatStartsWritesNothingToThePreferences() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let store = launch(with: defaults)
    // With an entry in the history already, so there's something that a write could save again.
    store.recordBreak(at: nine)

    // Each write saves the whole history, so the store writes only as an entry is added, rather than on each change
    // to the timer. A write posts this notification, even one of the same data.
    let writes = Writes()
    let observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification,
                                                          object: defaults, queue: nil) { _ in
        MainActor.assumeIsolated { writes.count += 1 }
    }
    defer { NotificationCenter.default.removeObserver(observer) }
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    store.record(&timer, at: nine.addingTimeInterval(20)) { $0.tick(at: 20, activity: .active) }
    #expect(writes.count == 0)
    store.record(&timer, at: nine.addingTimeInterval(25)) { $0.tick(at: 25, activity: .active) }
    #expect(writes.count == 1)
}

@MainActor @Test func nothingIsRecordedWhileTheHistoryIsOff() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    let store = launch(with: defaults)

    store.recordBreak(at: nine)
    #expect(store.history.entries.isEmpty)
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) == nil)
}

@MainActor @Test func aBreakThatStartedWhileTheHistoryWasOffIsNotRecordedOnceItsBackOn() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    let store = launch(with: defaults)
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    store.record(&timer, at: nine) { $0.tick(at: 20, activity: .active) }

    defaults.set(true, forKey: DefaultsKey.keepBreakHistory)
    store.record(&timer, at: nine.addingTimeInterval(5)) { $0.tick(at: 25, activity: .active) }
    #expect(store.history.entries.isEmpty)
    // The next break is recorded as usual.
    store.record(&timer, at: nine.addingTimeInterval(25)) { $0.tick(at: 45, activity: .active) }
    store.record(&timer, at: nine.addingTimeInterval(30)) { $0.tick(at: 50, activity: .active) }
    #expect(store.history.entries.count == 1)
}

@MainActor @Test func aBreakThatWasRunningAsTheHistoryTurnedOffIsNotRecordedOnceItsBackOn() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let store = launch(with: defaults)
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    store.record(&timer, at: nine) { $0.tick(at: 20, activity: .active) }

    // Settings applies the switch turning off by setting the timer, here to what it was, and the switch is back on
    // before the break ends.
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    store.record(&timer, at: nine.addingTimeInterval(1)) { $0.configure(workDuration: 20, breakDuration: 5, at: 21) }
    defaults.set(true, forKey: DefaultsKey.keepBreakHistory)
    store.record(&timer, at: nine.addingTimeInterval(5)) { $0.tick(at: 25, activity: .active) }
    #expect(store.history.entries.isEmpty)
}

@MainActor @Test func timeAwayThatBeganWhileTheHistoryWasOffIsNotRecordedOnceItsBackOn() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    let store = launch(with: defaults)
    // One short break before each long one, and that short break stopped, so the long break is next.
    var timer = BreakTimer(workDuration: 60, breakDuration: 10, longBreakDuration: 300, shortBreaksBeforeLongBreak: 1,
                           now: 0)
    store.record(&timer, at: nine) { $0.startBreak(at: 0, activity: .active) }
    store.record(&timer, at: nine.addingTimeInterval(5)) { $0.endBreak(at: 5) }
    store.record(&timer, at: nine.addingTimeInterval(20)) { $0.tick(at: 20, activity: .unavailable) }

    // The person is back an hour later, before the timer hears so, as when it misses the unlock, and turns the
    // history on in a Settings window that stayed open.
    defaults.set(true, forKey: DefaultsKey.keepBreakHistory)
    store.record(&timer, at: nine.addingTimeInterval(3620)) { $0.tick(at: 3620, activity: .active) }
    // The timer counts the hour as the long break, but it began while the history was off.
    #expect(timer.breakKind == .short)
    #expect(store.history.entries.isEmpty)
}

@MainActor @Test func clearingRemovesEveryEntryAndTheBreakThatsRunning() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let store = launch(with: defaults)
    store.recordBreak(at: nine)
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    store.record(&timer, at: nine.addingTimeInterval(20)) { $0.tick(at: 20, activity: .active) }

    store.clear()
    #expect(store.history.entries.isEmpty)
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) == nil)
    // The break that was running as the history was cleared started before, so it's cleared too.
    store.record(&timer, at: nine.addingTimeInterval(25)) { $0.tick(at: 25, activity: .active) }
    #expect(store.history.entries.isEmpty)
    #expect(launch(with: defaults).history.entries.isEmpty)
}

@MainActor @Test func aBreakThatOneStoreSavesIsKeptByAnotherOnTheSamePreferences() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // As an update opens the new version before the old one quits, so both read the history, here an empty one.
    let old = launch(with: defaults)
    let new = launch(with: defaults)

    old.recordBreak(at: nine)
    // The new one's next break is added to what's saved, so the old one's break stays.
    new.recordBreak(at: nine.addingTimeInterval(60))
    let entries = [
        BreakHistory.Entry(start: nine, end: nine.addingTimeInterval(1),
                           outcome: .break(.short, started: .due, ended: .ranFullLength)),
        BreakHistory.Entry(start: nine.addingTimeInterval(60), end: nine.addingTimeInterval(61),
                           outcome: .break(.short, started: .due, ended: .ranFullLength)),
    ]
    #expect(launch(with: defaults).history.entries == entries)
    // And the new one shows what it saved.
    #expect(new.history.entries == entries)
}

@MainActor @Test func entriesThatOneStoreClearsAreNotSavedAgainByAnotherOnTheSamePreferences() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let old = launch(with: defaults)
    old.recordBreak(at: nine)
    // The new one reads the break as it opens, and then the old one's history is cleared.
    let new = launch(with: defaults)
    #expect(new.history.entries.count == 1)
    old.clear()

    new.recordBreak(at: nine.addingTimeInterval(60))
    #expect(launch(with: defaults).history.entries == [
        BreakHistory.Entry(start: nine.addingTimeInterval(60), end: nine.addingTimeInterval(61),
                           outcome: .break(.short, started: .due, ended: .ranFullLength)),
    ])
}

/// A short break that came due at `start` and ran its full length, a second, as `recordBreak` records it.
private func fullBreak(at start: Date) -> BreakHistory.Entry {
    BreakHistory.Entry(start: start, end: start.addingTimeInterval(1),
                       outcome: .break(.short, started: .due, ended: .ranFullLength))
}

@MainActor @Test func entriesOlderThanTheDaysListedAreLeftOutAtLaunch() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // A break 9 days before the launch on Monday 30 November, which lists the days back to Tuesday 24 November. It was
    // kept since, as no break ended to leave it out, such as while reminders were paused or bradipo wasn't running.
    let old = fullBreak(at: moment("2026-11-21T09:00:00+01:00"))
    let recent = fullBreak(at: moment("2026-11-29T15:00:00+01:00"))
    defaults.set(BreakHistory(entries: [old, recent]).savedData, forKey: DefaultsKey.breakHistory)

    let store = launch(with: defaults)
    #expect(store.history.entries == [recent])
    // It's left out of what's saved too, not only of what Settings lists.
    #expect(BreakHistory(savedData: defaults.data(forKey: DefaultsKey.breakHistory)).entries == [recent])
}

@MainActor @Test func aLaunchWithNothingToLeaveOutWritesNothingToThePreferences() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    defaults.set(BreakHistory(entries: [fullBreak(at: nine)]).savedData, forKey: DefaultsKey.breakHistory)

    // Each write saves the whole history, which is the same as before when nothing is left out.
    let writes = Writes()
    let observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification,
                                                          object: defaults, queue: nil) { _ in
        MainActor.assumeIsolated { writes.count += 1 }
    }
    defer { NotificationCenter.default.removeObserver(observer) }
    #expect(launch(with: defaults).history.entries == [fullBreak(at: nine)])
    #expect(writes.count == 0)
}

@MainActor @Test func entriesOlderThanTheDaysListedAreLeftOutAsTheDayChanges() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let notifications = NotificationCenter()
    var today = nine
    let store = launch(with: defaults, notifications: notifications, now: { today })
    store.recordBreak(at: nine)

    // No break ends after it, as while reminders are paused. At midnight on Sunday 6 December, the oldest day listed
    // is still Monday 30 November, so it stays.
    today = moment("2026-12-06T00:00:00+01:00")
    notifications.post(name: .NSCalendarDayChanged, object: nil)
    #expect(store.history.entries == [fullBreak(at: nine)])
    // A day later, Monday 7 December lists the days back to Tuesday 1 December. With nothing left, Settings turns
    // Clear History off, and the saved history is removed, as clearing it does.
    today = moment("2026-12-07T00:00:00+01:00")
    notifications.post(name: .NSCalendarDayChanged, object: nil)
    #expect(store.history.entries.isEmpty)
    #expect(!store.hasSavedData)
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) == nil)
}

@MainActor @Test func entriesOlderThanTheDaysListedAreLeftOutAsSoonAsTheClockIsSetAhead() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let notifications = NotificationCenter()
    var today = nine
    let store = launch(with: defaults, notifications: notifications, now: { today })
    store.recordBreak(at: nine)

    // The clock is set ahead to Friday 25 December, which lists the days back to Saturday 19 December. The break is
    // left out right away, rather than once the next break ends.
    today = moment("2026-12-25T09:00:00+01:00")
    notifications.post(name: .NSSystemClockDidChange, object: nil)
    #expect(store.history.entries.isEmpty)
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) == nil)
    // Setting the clock back doesn't bring it back.
    today = nine
    notifications.post(name: .NSSystemClockDidChange, object: nil)
    #expect(store.history.entries.isEmpty)
}

@MainActor @Test func entriesOlderThanTheDaysListedAreLeftOutAlsoWhileTheHistoryIsOff() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // Turning the history off keeps what's saved. Being off, the history adds no break that would leave it out.
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    defaults.set(BreakHistory(entries: [fullBreak(at: moment("2026-11-21T09:00:00+01:00"))]).savedData,
                 forKey: DefaultsKey.breakHistory)

    #expect(launch(with: defaults).history.entries.isEmpty)
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) == nil)
}

@MainActor @Test func leavingOutOldEntriesKeepsABreakThatAnotherStoreSavedSince() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // A break on Tuesday 24 November, the oldest day that Monday 30 November lists.
    defaults.set(BreakHistory(entries: [fullBreak(at: moment("2026-11-24T12:00:00+01:00"))]).savedData,
                 forKey: DefaultsKey.breakHistory)
    // As an update opens the new version before the old one quits, so both read the history.
    let notifications = NotificationCenter()
    var today = nine
    let old = launch(with: defaults, notifications: notifications, now: { today })
    let new = launch(with: defaults)
    new.recordBreak(at: nine)

    // At midnight, Tuesday 1 December lists the days back to Wednesday 25 November. The old one leaves out the break
    // on the 24th from what's saved, read again rather than from its own copy, so the new one's break stays.
    today = moment("2026-12-01T00:00:00+01:00")
    notifications.post(name: .NSCalendarDayChanged, object: nil)
    #expect(BreakHistory(savedData: defaults.data(forKey: DefaultsKey.breakHistory)).entries == [fullBreak(at: nine)])
    #expect(old.history.entries == [fullBreak(at: nine)])
}

@MainActor @Test func damagedSavedDataIsAnEmptyHistoryThatTheNextBreakReplaces() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    defaults.set(Data("damaged".utf8), forKey: DefaultsKey.breakHistory)
    let store = launch(with: defaults)
    #expect(store.history.entries.isEmpty)

    store.recordBreak(at: nine)
    #expect(launch(with: defaults).history.entries.count == 1)

    // A value of another type under the key, as `defaults write` can leave there, reads as no data.
    defaults.set("damaged", forKey: DefaultsKey.breakHistory)
    #expect(launch(with: defaults).history.entries.isEmpty)
}

@MainActor @Test func savedDataThatReadsAsNoEntriesCanStillBeCleared() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // A later version saved its history in a form this one can't read, as after going back to this one. With the
    // history off, no break replaces it.
    defaults.set(false, forKey: DefaultsKey.keepBreakHistory)
    defaults.set(Data(#"{"version":2,"entries":[[1796025600,1796025720,"short","due","full"]]}"#.utf8),
                 forKey: DefaultsKey.breakHistory)
    let store = launch(with: defaults)
    store.recordBreak(at: nine)
    #expect(store.history.entries.isEmpty)
    #expect(store.hasSavedData)

    store.clear()
    #expect(defaults.object(forKey: DefaultsKey.breakHistory) == nil)
    #expect(!store.hasSavedData)
}

@MainActor @Test func theStoreCountsTheDaysOfItsHistory() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    // Settings lists the days later on Monday.
    let store = launch(with: defaults, now: { moment("2026-11-30T15:00:00+01:00") })
    store.recordBreak(at: nine)
    store.recordBreak(at: moment("2026-11-29T15:00:00+01:00"))

    let days = store.recentDays(7)
    #expect(days.count == 7)
    #expect(days[0].ranFullLength == 1)
    #expect(days[1].ranFullLength == 1)
    #expect(days[2].breaks == 0)
}

/// Counts the changes that a view which read the days would refresh for.
@MainActor private final class Refreshes {
    var count = 0
}

@MainActor @Test func whatShowsTheDaysRefreshesAsTheHistoryOrTheDayChanges() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let notifications = NotificationCenter()
    let store = launch(with: defaults, notifications: notifications)

    /// Whether `change` refreshes what read the days just before it. Like SwiftUI for a view's body, observation
    /// tracking reports the first change to what was read.
    func refreshes(after change: () -> Void) -> Bool {
        let refreshes = Refreshes()
        withObservationTracking {
            _ = store.recentDays(7)
        } onChange: {
            MainActor.assumeIsolated { refreshes.count += 1 }
        }
        change()
        return refreshes.count > 0
    }

    // At midnight, and as the clock or the time zone is set, the day can change with nothing else.
    #expect(refreshes { notifications.post(name: .NSCalendarDayChanged, object: nil) })
    #expect(refreshes { notifications.post(name: .NSSystemClockDidChange, object: nil) })
    #expect(refreshes { notifications.post(name: .NSSystemTimeZoneDidChange, object: nil) })
    #expect(refreshes { store.recordBreak(at: nine) })
    #expect(refreshes { store.clear() })
    // A break that starts adds nothing to show, so it refreshes nothing, though the store notes when it started.
    var timer = BreakTimer(workDuration: 20, breakDuration: 5, now: 0)
    #expect(!refreshes { store.record(&timer, at: nine) { $0.tick(at: 20, activity: .active) } })
}
