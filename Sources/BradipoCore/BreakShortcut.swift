import Foundation

/// Runs the shortcut that Settings chooses for a break that starts or ends, and lists the shortcuts to choose from.
/// Both go through the `shortcuts` command that comes with macOS, which runs a shortcut in the background, without
/// bringing the Shortcuts app forward.
public enum BreakShortcut {
    /// A shortcut in the Shortcuts app.
    public struct Shortcut: Hashable, Sendable {
        public let name: String
        /// Unlike the name, it stays the same when the shortcut is renamed, so it's what Settings saves.
        public let identifier: String

        public init(name: String, identifier: String) {
            self.name = name
            self.identifier = identifier
        }
    }

    /// What the `shortcuts` command said when it failed, as the log notes it.
    public struct Failure: LocalizedError, Equatable, Sendable {
        public let errorDescription: String?

        public init(errorDescription: String) {
            self.errorDescription = errorDescription
        }
    }

    /// The `shortcuts` command. Tests pass a stand-in for it.
    public static let tool = URL(filePath: "/usr/bin/shortcuts")

    /// The shortcuts in what `shortcuts list --show-identifiers` prints: a line for each, with the shortcut's name and
    /// then its identifier in parentheses. A line without them is left out.
    public static func shortcuts(listedIn output: String) -> [Shortcut] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            // The identifier is the last thing on the line, as a name can have parentheses of its own.
            guard line.hasSuffix(")"), let open = line.range(of: " (", options: .backwards) else { return nil }
            let identifier = line[open.upperBound..<line.index(before: line.endIndex)]
            guard !identifier.isEmpty else { return nil }
            return Shortcut(name: String(line[..<open.lowerBound]), identifier: String(identifier))
        }
    }

    /// The shortcuts in the Shortcuts app, in the order of their names. It waits for `shortcuts list`, which can be
    /// slow to answer, so call it off the main thread. A command that hasn't finished after `timeout` seconds is
    /// killed, and the list fails.
    ///
    /// - Throws: A `Failure` with what the command said or that it took too long, or else what `Process` reports for a
    ///   launch that fails.
    public static func list(tool: URL = tool, timeout: TimeInterval = 10) throws -> [Shortcut] {
        // Handing the pipes to the process autoreleases them on the thread that lists, as freeing the process can,
        // which keeps their files open until the thread empties its pool. A thread that lists again and again, such as
        // a dispatch queue's running block after block, can go long without emptying it, so the list has a pool of its
        // own, emptied as it returns.
        try autoreleasepool {
            let process = Process()
            process.executableURL = tool
            process.arguments = ["list", "--show-identifiers"]
            let output = Pipe()
            let errors = Pipe()
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = output
            process.standardError = errors
            let exited = exitSignal(of: process)
            try process.run()
            // Waited for on a thread of its own, so that this one can stop waiting at the deadline. A dispatch queue's
            // thread could be long in coming: the queues start no more threads while some dozens of theirs wait, or
            // while as many as there are processors are busy, which happens sooner on a machine with few of them.
            nonisolated(unsafe) var finished: (output: Data, failure: Failure?) = (Data(), nil)
            let done = DispatchSemaphore(value: 0)
            Thread {
                // Written before `done` signals, and read only after it has.
                finished = finish(process, output: output, errors: errors, exited: exited)
                done.signal()
            }.start()
            if done.wait(timeout: .now() + timeout) == .timedOut {
                // Settings starts no list while one is under way, so a command that never answered would keep it from
                // listing the shortcuts again until bradipo relaunches. Killed, it fails the list, and the next one
                // tries again. It's SIGKILL, as a command can ignore SIGTERM and go on, or exit with success on it,
                // having listed nothing.
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                // The list ends only once its command has, as it does when the command answers in time, so that
                // Settings never has two running. That's the command's exit, not the end of its pipes: a program that
                // the command started gets them as well, and can hold them open long after the command has gone. The
                // threads that read them are left to finish as they close, which frees them. A program that never
                // closes them keeps them and the threads until bradipo quits, so each list that times out this way
                // leaves its own pipes and threads behind, rather than keeping Settings from listing the shortcuts
                // again.
                exited.wait()
                // Passed on, as `exitSignal(of:)` explains.
                exited.signal()
                // However the command ended, what it listed by then may be short of the shortcuts, and Settings would
                // take the ones left out for deleted.
                // `String(format:)` has no locale, so the number reads as in the rest of the log's English,
                // such as 0.5.
                let seconds = String(format: "%g", timeout)
                throw Failure(errorDescription: "shortcuts didn't list the shortcuts within \(seconds) seconds.")
            }
            if let failure = finished.failure { throw failure }
            return shortcuts(listedIn: String(decoding: finished.output, as: UTF8.self))
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// What a shortcut is given as its input: a JSON dictionary with the event and the kind of break, in the words that
    /// a script is told them in. The Get Dictionary from Input action reads it, and a shortcut that takes no input
    /// ignores it.
    public static func input(for event: BreakEvent) -> String {
        #"{"event":"\#(event.words.event)","break":"\#(event.words.kind)"}"#
    }

    /// Starts the shortcut with `identifier` and returns without waiting for it to finish, so runs can overlap. It gets
    /// `input(for:)` as its input, and what it outputs is discarded. Once it has finished, `finished` is called on
    /// another thread, with what went wrong or with nil.
    ///
    /// - Returns: The running `shortcuts` command. Nothing needs to keep it. Don't set its termination handler, which
    ///   tells `run` when to call `finished`: `finished` says when the command ends.
    /// - Throws: What `Process` reports for a launch that fails.
    @discardableResult
    public static func run(identifier: String, for event: BreakEvent, tool: URL = tool,
                           finished: @escaping @Sendable (Failure?) -> Void) throws -> Process {
        let process = Process()
        process.executableURL = tool
        // After `--`, an identifier that starts with a hyphen, such as `-h`, is still the shortcut to run rather than
        // an option, which could have the command print its help and run nothing.
        process.arguments = ["run", "--", identifier]
        // The input waits in the pipe for the command to read it. Written once the command has started, it could find
        // the command gone, such as for a shortcut that doesn't exist, and writing to a pipe that nobody reads would
        // end this process.
        let input = Pipe()
        try input.fileHandleForWriting.write(contentsOf: Data(Self.input(for: event).utf8))
        try input.fileHandleForWriting.close()
        let errors = Pipe()
        process.standardInput = input
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        let exited = exitSignal(of: process)
        try process.run()
        // On a thread of its own rather than a dispatch queue's, as it waits for as long as the shortcut runs. The
        // dispatch queues share some dozens of threads, which shortcuts that never finish could otherwise use up.
        Thread { finished(finish(process, output: nil, errors: errors, exited: exited).failure) }.start()
        return process
    }

    /// Signals once `process`, which hasn't started yet, has exited, by when its status is final. Each wait for it
    /// passes the signal on, by signalling again, so that both `list` and the thread that reads its command can wait
    /// for the one exit.
    ///
    /// `Process` calls its termination handler on a queue that starts a thread whenever one is needed. Without one, it
    /// announces the exit on the run loop of the thread that started the command instead, which keeps the command and
    /// its pipes until that run loop runs or the thread ends: a dispatch queue's thread does neither, so each command
    /// started there would keep its pipes open. And `waitUntilExit`, which runs the run loop of the thread that waits,
    /// can come back some 70 milliseconds after the exit.
    private static func exitSignal(of process: Process) -> DispatchSemaphore {
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        return exited
    }

    /// Waits for `process`, which has started, to finish, as `exited` from `exitSignal(of:)` signals, and returns what
    /// it printed to `output` and what went wrong. The pipes are read as the process prints, `output` on another
    /// thread. A process that has filled a pipe waits for room to print more, so one that filled `errors` while
    /// `output` was read to its end would never finish.
    private static func finish(_ process: Process, output: Pipe?, errors: Pipe,
                               exited: DispatchSemaphore) -> (output: Data, failure: Failure?) {
        // Written on the other thread before it leaves the group, and read only once the group has been left.
        nonisolated(unsafe) var printed = Data()
        let reading = DispatchGroup()
        if let output {
            reading.enter()
            // On a thread of its own rather than a dispatch queue's, which could be long in coming, as `list` explains.
            Thread {
                printed = output.fileHandleForReading.readDataToEndOfFile()
                reading.leave()
            }.start()
        }
        let said = start(of: errors.fileHandleForReading)
        reading.wait()
        exited.wait()
        // Passed on, as `exitSignal(of:)` explains.
        exited.signal()
        return (printed, failure(of: process, said: said))
    }

    /// The first few kilobytes that come through `handle`, which is read to its end, so that its writer never waits
    /// for room. That's far more than the line or two that `shortcuts` says when something goes wrong, and a shortcut
    /// that says much more doesn't fill the log.
    private static func start(of handle: FileHandle) -> Data {
        let limit = 4096
        var kept = Data()
        // Each chunk read is autoreleased, and a thread such as the one that `run` waits on empties its pool only as it
        // ends. A pool for each read frees the chunk once it's been looked at, rather than holding all that a shortcut
        // says until it finishes.
        while let chunk = autoreleasepool(invoking: { try? handle.read(upToCount: 65536) }), !chunk.isEmpty {
            kept.append(chunk.prefix(max(0, limit - kept.count)))
        }
        return kept
    }

    /// What went wrong with the command that has exited, from what it `said`, or nil if it succeeded.
    private static func failure(of process: Process, said: Data) -> Failure? {
        guard process.terminationReason != .exit || process.terminationStatus != 0 else { return nil }
        let said = String(decoding: said, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard said.isEmpty else { return Failure(errorDescription: said) }
        // For a command that a signal stopped, such as one that crashed, the status is the signal's number.
        let status = process.terminationStatus
        return Failure(errorDescription: process.terminationReason == .uncaughtSignal
            ? "shortcuts was stopped by signal \(status)." : "shortcuts exited with status \(status).")
    }
}
