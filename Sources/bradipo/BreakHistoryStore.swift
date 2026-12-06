import BradipoCore
import Foundation
import Observation

/// The break history, kept on this Mac in bradipo's own preferences, which `brew uninstall --zap` removes with the
/// rest of them. The store keeps a copy in memory for Settings to list. It reads the preferences as it's made, and
/// again as it adds an entry, which it saves right away.
///
/// A view that reads `recentDays` refreshes as an entry is added, as the history is cleared, and as the day changes,
/// also when the clock or the time zone is set.
@MainActor @Observable
final class BreakHistoryStore {
    private(set) var history: BreakHistory
    /// Counts the times the day may have changed: at midnight, and as the clock or the time zone is set. Reading it in
    /// `recentDays` makes a view that shows the days refresh then.
    private var dayChanges = 0
    @ObservationIgnored private var recorder = BreakHistory.Recorder()
    @ObservationIgnored private let defaults: UserDefaults

    /// - Parameter notifications: Where the store learns that the day may have changed.
    init(defaults: UserDefaults = .standard, notifications: NotificationCenter = .default) {
        self.defaults = defaults
        history = BreakHistory(savedData: defaults.data(forKey: DefaultsKey.breakHistory))
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.dayChanges += 1 }
            }
        }
    }

    /// Whether breaks are added to the history, as set in Settings.
    var isKept: Bool { defaults.bool(forKey: DefaultsKey.keepBreakHistory) }

    /// Adds what one change to the timer amounts to, if anything, as `BreakHistory.Recorder` finds it from the timer
    /// before the change and after it, at `date` on the wall clock, and leaves out the entries older than the days
    /// that `calendar` lists, as `BreakHistory.add` explains. While the history is off, the recorder forgets the
    /// break that's running, so one that started then isn't added once the history is back on either.
    ///
    /// The entry goes into the history as saved, read again just before, rather than into the copy in memory. Two
    /// instances of bradipo can share the preferences for a moment, as an update opens the new one before the old one
    /// quits, and saving the copy would lose an entry that the other one saved since, or bring back what it cleared.
    func record(from old: BreakTimer, to new: BreakTimer, at date: Date,
                in calendar: Calendar = .autoupdatingCurrent) {
        guard isKept else {
            recorder = BreakHistory.Recorder()
            return
        }
        guard let entry = recorder.entry(from: old, to: new, at: date) else { return }
        var saved = BreakHistory(savedData: defaults.data(forKey: DefaultsKey.breakHistory))
        saved.add(entry, at: date, in: calendar)
        defaults.set(saved.savedData, forKey: DefaultsKey.breakHistory)
        history = saved
    }

    /// Removes every entry, and forgets the break that's running, so it isn't added as it ends either.
    func clear() {
        history = BreakHistory()
        recorder = BreakHistory.Recorder()
        defaults.removeObject(forKey: DefaultsKey.breakHistory)
    }

    /// The day of `date` and the days before it, `count` in all and newest first, in the days of `calendar`, as
    /// `BreakHistory.recentDays` explains. By default, it's today in the person's calendar and time zone.
    func recentDays(_ count: Int, at date: Date = Date(),
                    in calendar: Calendar = .autoupdatingCurrent) -> [BreakHistory.Day] {
        _ = dayChanges
        return history.recentDays(count, at: date, in: calendar)
    }
}
