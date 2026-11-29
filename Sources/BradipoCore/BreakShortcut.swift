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
    /// slow to answer, so call it off the main thread.
    ///
    /// - Throws: A `Failure` with what the command said, or else what `Process` reports for a launch that fails.
    public static func list(tool: URL = tool) throws -> [Shortcut] {
        let process = Process()
        process.executableURL = tool
        process.arguments = ["list", "--show-identifiers"]
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        try process.run()
        // Read before waiting, as a long list fills the pipe, and the command then waits for room to print the rest.
        let listed = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if let failure = failure(of: process, errors: errors) { throw failure }
        return shortcuts(listedIn: String(decoding: listed, as: UTF8.self))
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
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
    /// - Returns: The running `shortcuts` command. Nothing needs to keep it.
    /// - Throws: What `Process` reports for a launch that fails.
    @discardableResult
    public static func run(identifier: String, for event: BreakEvent, tool: URL = tool,
                           finished: @escaping @Sendable (Failure?) -> Void) throws -> Process {
        let process = Process()
        process.executableURL = tool
        process.arguments = ["run", identifier]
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
        process.terminationHandler = { finished(failure(of: $0, errors: errors)) }
        try process.run()
        return process
    }

    /// What the command that has exited said went wrong, or nil if it succeeded. Its errors are read only once it has
    /// exited, which is enough for the line or two that `shortcuts` prints, as the pipe holds them meanwhile.
    private static func failure(of process: Process, errors: Pipe) -> Failure? {
        guard process.terminationReason != .exit || process.terminationStatus != 0 else { return nil }
        let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let status = process.terminationStatus
        return Failure(errorDescription: said.isEmpty ? "shortcuts exited with status \(status)." : said)
    }
}
