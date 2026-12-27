import BradipoCore
import Foundation
import Testing
@testable import bradipo

func calendar(in timeZone: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: timeZone)!
    return calendar
}

/// In 2026, Rome's clocks go forward an hour on Sunday 29 March at 2:00, and back on Sunday 25 October at 3:00.
let rome = calendar(in: "Europe/Rome")

/// A moment written with its offset from UTC, which tells apart the two 2:30s on the night the clocks go back.
func moment(_ text: String) -> Date {
    try! Date(text, strategy: .iso8601)
}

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

extension WorkingHours {
    /// The days used in the tests, by the weekday numbers of `Calendar`.
    struct Days {
        let weekdays: [Int]
        static let sunday = Self(weekdays: [1])
        static let monday = Self(weekdays: [2])
        static let friday = Self(weekdays: [6])
        static let saturday = Self(weekdays: [7])
        static let mondayToFriday = Self(weekdays: Array(2...6))
    }

    /// The same block on each of the chosen days.
    init(start: Int, end: Int, days: Days) {
        self.init()
        for weekday in days.weekdays { self[weekday: weekday] = [Block(start: start, end: end)] }
    }
}

/// The folder where the tests' defaults are saved, which goes as the run ends. Removing a domain empties its file but
/// doesn't delete it, so domains saved in ~/Library/Preferences, as those with a plain name are, would pile up there.
private let defaultsFolder: URL = {
    atexit { try? FileManager.default.removeItem(at: defaultsFolder) }
    return FileManager.default.temporaryDirectory.appending(path: "bradipo-tests-\(UUID().uuidString)")
}()

/// A set of defaults of its own, as on a Mac that bradipo has never run on, and the name of its domain, which the test
/// removes once it's done. The name is a path, which is where the domain is saved.
func emptyDefaults() throws -> (defaults: UserDefaults, suite: String) {
    let suite = defaultsFolder.appending(path: UUID().uuidString).path
    return (try #require(UserDefaults(suiteName: suite)), suite)
}

/// Empty defaults with the settings' defaults registered, as at launch.
@MainActor func registeredDefaults() throws -> (defaults: UserDefaults, suite: String) {
    let (defaults, suite) = try emptyDefaults()
    DefaultsKey.registerSettings(in: defaults, domain: suite)
    return (defaults, suite)
}

/// What another thread hands a test, which waits for it with a deadline. A time limit can't stop a thread that's stuck
/// in a read or a wait, so a test that waited without one for a command that never finishes would hold up the run
/// rather than fail.
final class Handover<Value: Sendable>: @unchecked Sendable {
    private let done = DispatchSemaphore(value: 0)
    /// Set once, before `done` signals, and read only after it has.
    private var value: Value?

    func finish(_ value: Value) {
        self.value = value
        done.signal()
    }

    /// The value, or nil if it didn't come in time. A value that's optional itself, such as no failure, comes back
    /// wrapped, so it isn't taken for one that didn't come.
    func wait(seconds: Double) -> Value? {
        done.wait(timeout: .now() + seconds) == .success ? value : nil
    }
}

/// A folder of its own in the temporary directory, for the files that a test writes, which goes with them once
/// nothing holds it.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    /// A new file in the folder that holds `text`, which is executable unless it's told not to be.
    func file(_ name: String, _ text: String, executable: Bool = true) -> URL {
        let file = url.appending(path: name)
        #expect(FileManager.default.createFile(atPath: file.path, contents: Data(text.utf8),
                                               attributes: [.posixPermissions: executable ? 0o755 : 0o644]))
        return file
    }

    /// A new shell script in the folder that runs `commands`.
    func script(_ name: String, running commands: String) -> URL {
        file(name, "#!/bin/sh\n\(commands)\n")
    }
}
