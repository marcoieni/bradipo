import Foundation

/// Runs the file that Settings chooses for a break that starts or ends.
public enum BreakScript {
    /// What keeps a chosen file from running, in the words that its row in Settings and the log say it with. They're
    /// inline Markdown, whose code the row shows in a monospaced font.
    public enum Problem: LocalizedError, Equatable, Sendable {
        case missing
        case notExecutable

        public var errorDescription: String? { words() }

        /// The words in the language of `locale`.
        public func words(in locale: Locale = .interface) -> String {
            switch self {
            case .missing: String(bradipo: "The file is missing.", locale: locale)
            case .notExecutable:
                String(bradipo: "The file isn't executable. Run `chmod +x` on it in Terminal.", locale: locale)
            }
        }
    }

    /// How a script that started ended without succeeding, as the log notes it.
    public struct Failure: LocalizedError, Equatable, Sendable {
        public let errorDescription: String?

        init(errorDescription: String) {
            self.errorDescription = errorDescription
        }
    }

    /// What keeps the file at `path` from running, or nil if nothing that shows without running it does. A script
    /// with no shebang line, or with one that names a missing interpreter, only fails as it runs. A folder or an app,
    /// which the file manager counts as executable, leaves no file to run, so the file is missing. Settings doesn't let
    /// one be chosen, but one can take the place of the chosen file.
    public static func problem(atPath path: String) -> Problem? {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), !isFolder.boolValue else {
            return .missing
        }
        return FileManager.default.isExecutableFile(atPath: path) ? nil : .notExecutable
    }

    /// What a script is told about its event, so that one script can serve both events and both kinds of break.
    private static func environment(for event: BreakEvent) -> [String: String] {
        ["BRADIPO_EVENT": event.words.event, "BRADIPO_BREAK": event.words.kind]
    }

    /// Starts the file at `path` as a program and returns without waiting for it to finish, so runs can overlap. The
    /// file is run directly rather than by a shell, so a script's shebang line picks its interpreter. It gets no
    /// arguments, and the environment of this process with `BRADIPO_EVENT` and `BRADIPO_BREAK` on top, which tell it
    /// the event and the kind of break. It has nothing to read on its standard input, and what it prints is discarded.
    /// Once it has exited, `finished` is called on another thread, with how it failed or with nil.
    ///
    /// Starting a program reads its file, which a disk can be slow to hand over, so call this off the main thread.
    ///
    /// - Returns: The running program. Nothing needs to keep it. Don't set its termination handler, which calls
    ///   `finished`.
    /// - Throws: The `Problem` with the file, or else what `Process` reports for a launch that fails.
    @discardableResult
    public static func run(atPath path: String, for event: BreakEvent,
                           finished: @escaping @Sendable (Failure?) -> Void = { _ in }) throws -> Process {
        // `Process` says that a file that isn't executable doesn't exist.
        if let problem = problem(atPath: path) { throw problem }
        let process = Process()
        process.executableURL = URL(filePath: path)
        process.environment = ProcessInfo.processInfo.environment.merging(environment(for: event)) { $1 }
        // Otherwise the script would share this process's input and output, which are a terminal's when bradipo is
        // run from one.
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        // Without a termination handler, `Process` announces the exit on the run loop of the thread that started the
        // script, which keeps it until that run loop runs or the thread ends. The app starts scripts on a dispatch
        // queue, whose thread does neither while it's busy, so scripts that had run could pile up in memory. Any
        // handler lets each go once it has exited. This one is handed the script rather than holding on to it, which
        // would keep it.
        process.terminationHandler = { finished(failure(of: $0)) }
        try process.run()
        return process
    }

    /// How the script that has exited failed, or nil if it succeeded. A script that started and then failed, such as
    /// one that exits with a status other than 0, has nothing else that tells of it, as what it prints is discarded.
    private static func failure(of process: Process) -> Failure? {
        process.exitFailure(naming: "The script").map(Failure.init)
    }
}

extension Process {
    /// How the program that has exited failed, in a sentence that calls it `name`, such as "The script exited with
    /// status 1.", or nil if it succeeded.
    func exitFailure(naming name: String) -> String? {
        guard terminationReason != .exit || terminationStatus != 0 else { return nil }
        // For a program that a signal stopped, such as one that crashed, the status is the signal's number.
        let status = terminationStatus
        return terminationReason == .uncaughtSignal
            ? "\(name) was stopped by signal \(status)." : "\(name) exited with status \(status)."
    }
}
