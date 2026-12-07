import BradipoCore
import Foundation
import Observation

/// The break history, kept on this Mac in bradipo's own preferences, which `brew uninstall --zap` removes with the
/// rest of them. The store keeps a copy in memory for Settings to list. It reads the preferences as it's made, again
/// as it adds an entry, which it saves right away, and again as the day may have changed.
///
/// The history keeps only the days that Settings lists. The store leaves out older entries as a break ends, and also
/// as it's made and as the day may have changed, so that none stays while no break ends, such as while reminders are
/// paused or the history is off.
///
/// A view that reads `recentDays` refreshes as an entry is added, as the history is cleared, and as the day changes,
/// also when the clock or the time zone is set.
@MainActor @Observable
final class BreakHistoryStore {
    private(set) var history = BreakHistory()
    /// Whether anything is saved, for Clear History to remove. Saved data can read as no entries, as damaged data or
    /// data that a later version saved does, and while the history is off, no break replaces it.
    private(set) var hasSavedData = false
    /// Counts the times the day may have changed: at midnight, and as the clock or the time zone is set. Reading it in
    /// `recentDays` makes a view that shows the days refresh then.
    private var dayChanges = 0
    @ObservationIgnored private var recorder = BreakHistory.Recorder()
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date

    /// - Parameters:
    ///   - notifications: Where the store learns that the day may have changed.
    ///   - calendar: The days of the history: those that `recentDays` lists, and by which the store leaves out old
    ///     entries.
    ///   - now: The moment on the wall clock, at which the store leaves out old entries as it's made and as the day may
    ///     have changed, and whose day `recentDays` lists first.
    init(defaults: UserDefaults = .standard, notifications: NotificationCenter = .default,
         calendar: Calendar = .autoupdatingCurrent, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.readLeavingOutOldEntries()
                    self?.dayChanges += 1
                }
            }
        }
        // Only once the store listens, so that a midnight between this first read and listening isn't missed.
        readLeavingOutOldEntries()
    }

    /// Reads the history as saved, and leaves out the entries older than the days that the store's calendar lists
    /// now, as `BreakHistory.leaveOutOldEntries` explains. It saves the history only if it left out any, so a launch
    /// or a change of day with nothing to leave out writes nothing. Like `record`, it reads what's saved rather than
    /// the copy in memory, and the copy in memory follows, so Clear History is off once nothing is left saved.
    private func readLeavingOutOldEntries() {
        var saved = savedHistory
        if saved.leaveOutOldEntries(at: now(), in: calendar) { save(saved) }
        show(saved)
    }

    /// Whether breaks are added to the history, as set in Settings.
    var isKept: Bool { defaults.bool(forKey: DefaultsKey.keepBreakHistory) }

    /// Adds what one change to the timer amounts to, if anything, as `BreakHistory.Recorder` finds it from the timer
    /// before the change and after it, at `date` on the wall clock, and leaves out the entries older than the days
    /// that the store's calendar lists then, as `BreakHistory.add` explains. While the history is off, the recorder
    /// forgets the break that's running, so one that started then isn't added once the history is back on either.
    /// Settings sets the timer as the switch turns off, so a break that's running then is forgotten too.
    ///
    /// The entry goes into the history as saved, read again just before, rather than into the copy in memory. Two
    /// instances of bradipo can share the preferences for a moment, as an update opens the new one before the old one
    /// quits, and saving the copy would lose an entry that the other one saved since, or bring back what it cleared.
    func record(from old: BreakTimer, to new: BreakTimer, at date: Date) {
        guard isKept else {
            recorder = BreakHistory.Recorder()
            return
        }
        guard let entry = recorder.entry(from: old, to: new, at: date) else { return }
        var saved = savedHistory
        saved.add(entry, at: date, in: calendar)
        save(saved)
        show(saved)
    }

    /// The history as saved, read again, rather than the copy in memory, which another instance can have changed.
    private var savedHistory: BreakHistory {
        BreakHistory(savedData: defaults.data(forKey: DefaultsKey.breakHistory))
    }

    /// Saves `saved`, or removes what's saved once it has no entries left, as `clear` does.
    private func save(_ saved: BreakHistory) {
        if saved.entries.isEmpty {
            defaults.removeObject(forKey: DefaultsKey.breakHistory)
        } else {
            defaults.set(saved.savedData, forKey: DefaultsKey.breakHistory)
        }
    }

    /// Shows `saved`, and whether anything is saved for Clear History to remove.
    private func show(_ saved: BreakHistory) {
        history = saved
        hasSavedData = defaults.object(forKey: DefaultsKey.breakHistory) != nil
    }

    /// Removes every entry, and what's saved even if it reads as none, and forgets the break that's running, so it
    /// isn't added as it ends either.
    func clear() {
        defaults.removeObject(forKey: DefaultsKey.breakHistory)
        show(BreakHistory())
        recorder = BreakHistory.Recorder()
    }

    /// Today and the days before it, `count` in all and newest first, by the store's clock and in the days of its
    /// calendar, as `BreakHistory.recentDays` explains. In the app, that's the person's calendar and time zone.
    func recentDays(_ count: Int) -> [BreakHistory.Day] {
        _ = dayChanges
        return history.recentDays(count, at: now(), in: calendar)
    }
}
