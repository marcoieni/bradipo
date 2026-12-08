import BradipoCore
import Foundation
import Testing
@testable import bradipo

/// 14:00 on Monday 30 November 2026 in Rome, which tests in several files take as now. They rely on both the hour and
/// the weekday, such as for a pause until 14:00, which has gone by, or for the next Monday, which goes by its date.
let mondayAfternoon = moment("2026-11-30T14:00:00+01:00")

/// English as written in Britain, which puts the day before the month and keeps a 24-hour clock.
let british = Locale(identifier: "en_GB")

/// The 20-minute work interval that bradipo starts with, when `seconds` of it are left.
func workInterval(left seconds: TimeInterval) -> BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.tick(at: 20 * 60 - seconds, activity: .active)
    return timer
}

/// A set of defaults of its own, as on a Mac that bradipo has never run on, with the settings' defaults registered as
/// at launch, and the name of its domain, which the test removes once it's done.
@MainActor func registeredDefaults() throws -> (defaults: UserDefaults, suite: String) {
    let suite = "bradipo-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    return (defaults, suite)
}
