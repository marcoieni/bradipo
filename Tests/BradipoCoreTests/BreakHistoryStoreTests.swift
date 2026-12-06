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
/// reach other tests.
@MainActor private func launch(with defaults: UserDefaults) -> BreakHistoryStore {
    BreakHistoryStore(defaults: defaults, notifications: NotificationCenter())
}

@MainActor @Test func aBreakThatEndsIsSavedForTheNextLaunch() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let store = launch(with: defaults)
    #expect(store.history.entries.isEmpty)

    store.recordBreak(at: nine)
    let entry = BreakHistory.Entry(start: nine, end: nine.addingTimeInterval(1),
                                   outcome: .break(.short, started: .due, ended: .ranFullLength))
    #expect(store.history.entries == [entry])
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

@MainActor @Test func theStoreCountsTheDaysOfItsHistory() throws {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    let store = launch(with: defaults)
    store.recordBreak(at: nine)
    store.recordBreak(at: moment("2026-11-29T15:00:00+01:00"))

    let days = store.recentDays(7, at: moment("2026-11-30T15:00:00+01:00"), in: rome)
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
    let store = BreakHistoryStore(defaults: defaults, notifications: notifications)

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
