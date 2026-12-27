import Darwin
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
    /// slow to answer, so call it off the main thread. If the command or its output pipes haven't finished after
    /// `timeout` seconds, the list fails and a still-running command is killed.
    ///
    /// - Throws: A `Failure` with what the command said or that it took too long, or else what `Process` reports for a
    ///   launch that fails, or a pipe error.
    public static func list(tool: URL = tool, timeout: TimeInterval = 10) throws -> [Shortcut] {
        // A thread can list repeatedly without emptying its autorelease pool. Release Foundation's Process and
        // Pipe objects at the end of each list.
        try autoreleasepool {
            let process = Process()
            process.executableURL = tool
            process.arguments = ["list", "--show-identifiers"]
            let output = try makePipe()
            let errors = try makePipe()
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = output
            process.standardError = errors
            let exited = exitSignal(of: process)
            try process.run()
            let deadline = DispatchTime.now() + timeout
            var timeoutFailure: Failure {
                let seconds = String(format: "%g", timeout)
                return Failure(errorDescription: "shortcuts didn't list the shortcuts within \(seconds) seconds.")
            }
            let listed: (output: Data, errors: Data)
            do {
                guard let data = try readPipes(output: output.fileHandleForReading, errors: errors.fileHandleForReading,
                                               until: deadline),
                      exited.wait(timeout: deadline) == .success else {
                    // A partial list would make Settings take the shortcuts left out for deleted.
                    throw timeoutFailure
                }
                listed = data
            } catch {
                // A command can ignore SIGTERM. Reap the direct command before Settings starts another list.
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                exited.wait()
                throw error
            }
            // poll rounds up to milliseconds, and a timed wait can succeed after its deadline if the command
            // already exited. Both pipes and the command are done now, so a late result needs no cleanup.
            guard DispatchTime.now() < deadline else { throw timeoutFailure }
            if let failure = failure(of: process, said: listed.errors) { throw failure }
            return shortcuts(listedIn: String(decoding: listed.output, as: UTF8.self))
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// A list needs both pipes to reach EOF by its deadline. A run has no deadline and its output is discarded,
    /// so its first pipe signals the command's exit instead. A descendant can keep standard error open after
    /// that, so collect only the diagnostics already in the pipe, then let both read ends go.
    /// A descendant that writes to standard error after we close it may get a broken pipe.
    private static func readPipes(output: FileHandle, errors: FileHandle,
                                  until deadline: DispatchTime?) throws -> (output: Data, errors: Data)? {
        defer {
            try? output.close()
            try? errors.close()
        }
        var pipes = [output, errors].map { pollfd(fd: $0.fileDescriptor, events: Int16(POLLIN), revents: 0) }
        var buffer = [UInt8](repeating: 0, count: 65536)
        var printed = Data()
        var said = Data()
        while pipes.contains(where: { $0.fd >= 0 }) {
            let milliseconds: Int32
            if let end = deadline?.uptimeNanoseconds {
                let now = DispatchTime.now().uptimeNanoseconds
                guard now < end else { return nil }
                let remaining = end - now
                milliseconds = Int32(clamping: (remaining - 1) / 1_000_000 + 1)
            } else if pipes[0].fd >= 0 {
                milliseconds = -1 // Wait for diagnostics or the command's exit.
            } else {
                if said.count == errorLimit { break }
                milliseconds = 0 // The command has exited. Don't wait for more diagnostics.
            }
            let ready = poll(&pipes, nfds_t(pipes.count), milliseconds)
            if ready == 0 && milliseconds == 0 { break }
            if ready < 0 {
                let code = errno
                if code == EINTR { continue }
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
            }
            // This thread is the only reader, so data reported ready stays ready for read(). Take one chunk per
            // pipe to give both writers room and revisit the deadline even under continuous output. A hangup can
            // arrive with bytes still buffered, so only a read of zero marks EOF.
            for index in pipes.indices where pipes[index].revents != 0 {
                let count = read(pipes[index].fd, &buffer, buffer.count)
                if count < 0 {
                    let code = errno
                    if code == EINTR { continue }
                    throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
                }
                if count == 0 {
                    pipes[index].fd = -1 // poll ignores this pipe from now on.
                } else if index == 0 {
                    printed.append(buffer, count: count)
                } else {
                    said.append(buffer, count: min(count, errorLimit - said.count))
                }
            }
        }
        return (printed, said)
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
    /// - Throws: A pipe error or what `Process` reports for a launch that fails.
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
        let input = try makePipe()
        try input.fileHandleForWriting.write(contentsOf: Data(Self.input(for: event).utf8))
        try input.fileHandleForWriting.close()
        let errors = try makePipe()
        process.standardInput = input
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errors
        // Closing this pipe wakes the thread even when a descendant still holds the error pipe open.
        let exited = try makePipe()
        process.terminationHandler = { _ in try? exited.fileHandleForWriting.close() }
        do {
            try process.run()
        } catch {
            // Foundation keeps the handler, and with it both ends of the exit pipe, after a failed launch.
            process.terminationHandler = nil
            throw error
        }
        // On a thread of its own rather than a dispatch queue's, as it waits for as long as the shortcut runs. The
        // dispatch queues share some dozens of threads, which shortcuts that never finish could otherwise use up.
        Thread {
            let data = try? readPipes(output: exited.fileHandleForReading, errors: errors.fileHandleForReading,
                                      until: nil)
            // Normally the exit pipe already told us the command is gone. Even if a pipe failed, its
            // termination status is only safe to read after it has exited.
            process.waitUntilExit()
            finished(failure(of: process, said: data?.errors ?? Data()))
        }.start()
        return process
    }

    /// Despite its nonoptional signature, Pipe() can return nil when the process runs out of descriptors.
    /// Reading either handle's descriptor then gives zero, which would have the worker read standard input.
    private static func makePipe() throws -> Pipe {
        guard let pipe = Pipe() as Pipe? else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EMFILE) }
        return pipe
    }

    /// Signals once `process`, which hasn't started yet, has exited, by when its status is final.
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

    private static let errorLimit = 4096

    /// What went wrong with the command that has exited, from what it `said`, or nil if it succeeded.
    private static func failure(of process: Process, said: Data) -> Failure? {
        guard let exitFailure = process.exitFailure(naming: "shortcuts") else { return nil }
        let said = String(decoding: said, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return Failure(errorDescription: said.isEmpty ? exitFailure : said)
    }
}
