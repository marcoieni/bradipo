import BradipoCore
import Foundation
import Testing

private typealias Shortcut = BreakShortcut.Shortcut

@Test func aShortcutIsToldItsEventAndTheKindOfBreak() {
    // People's shortcuts read these keys and values, so they're spelled out here rather than taken from the code.
    // They're the words that a script is told, so one vocabulary serves both. Each event comes with each kind of
    // break, so that code that called every start long and every end short would fail.
    #expect(BreakShortcut.input(for: .started(.short)) == #"{"event":"break-start","break":"short"}"#)
    #expect(BreakShortcut.input(for: .started(.long)) == #"{"event":"break-start","break":"long"}"#)
    #expect(BreakShortcut.input(for: .ended(.short)) == #"{"event":"break-end","break":"short"}"#)
    #expect(BreakShortcut.input(for: .ended(.long)) == #"{"event":"break-end","break":"long"}"#)
}

@Test func aListedLineGivesTheShortcutsNameAndIdentifier() {
    // As `shortcuts list --show-identifiers` prints it.
    #expect(BreakShortcut.shortcuts(listedIn: "Pause Music (6A3F0C1E-8B52-4D7A-9E1F-2C3B4A5D6E7F)\n")
        == [Shortcut(name: "Pause Music", identifier: "6A3F0C1E-8B52-4D7A-9E1F-2C3B4A5D6E7F")])
}

@Test func aNameCanHaveParenthesesOfItsOwn() {
    // Only the last parentheses on the line hold the identifier.
    #expect(BreakShortcut.shortcuts(listedIn: "Focus (Work) (6A3F0C1E-8B52-4D7A-9E1F-2C3B4A5D6E7F)\n")
        == [Shortcut(name: "Focus (Work)", identifier: "6A3F0C1E-8B52-4D7A-9E1F-2C3B4A5D6E7F")])
}

@Test func aLineWithoutAnIdentifierIsLeftOut() {
    // Such a line would come from a format that isn't understood, and there would be no identifier to run.
    #expect(BreakShortcut.shortcuts(listedIn: "Pause Music\n").isEmpty)
}

/// The shortcuts that a list on another thread found, for a test to wait for with a deadline.
private final class Listing: @unchecked Sendable {
    private let done = DispatchSemaphore(value: 0)
    /// Set once, before `done` signals, and read only after it has.
    private var shortcuts: [Shortcut]?

    func finish(_ shortcuts: [Shortcut]?) {
        self.shortcuts = shortcuts
        done.signal()
    }

    /// The shortcuts, or nil if the list failed or didn't finish in time.
    func wait(seconds: Double) -> [Shortcut]? {
        done.wait(timeout: .now() + seconds) == .success ? shortcuts : nil
    }
}

/// Runs `BreakShortcut` against a stand-in for the `shortcuts` command: a shell script that each test writes.
final class BreakShortcutCommandTests {
    private let files = FileManager.default
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    init() throws {
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? files.removeItem(at: folder) }

    /// A stand-in for `shortcuts` that runs `commands`.
    private func tool(_ commands: String) -> URL {
        let tool = folder.appending(path: "shortcuts")
        #expect(files.createFile(atPath: tool.path, contents: Data("#!/bin/sh\n\(commands)\n".utf8),
                                 attributes: [.posixPermissions: 0o755]))
        return tool
    }

    /// Runs a shortcut through a stand-in for `shortcuts` that runs `commands`, and waits until it has finished.
    private func runToTheEnd(_ commands: String, for event: BreakEvent = .started(.short)) async throws
        -> BreakShortcut.Failure? {
        let tool = tool(commands)
        return try await withCheckedThrowingContinuation { finished in
            do {
                try BreakShortcut.run(identifier: "6A3F0C1E", for: event, tool: tool) { finished.resume(returning: $0) }
            } catch {
                finished.resume(throwing: error)
            }
        }
    }

    @Test func aShortcutRunsByItsIdentifierWithTheEventAsItsInput() async throws {
        // The stand-in writes down its arguments and then what it reads, which is the shortcut's input.
        let record = folder.appending(path: "record").path
        let failure = try await runToTheEnd("""
            echo "$*" > '\(record)'
            cat >> '\(record)'
            """, for: .ended(.long))
        #expect(failure == nil)
        #expect(try String(contentsOfFile: record, encoding: .utf8)
            == #"run 6A3F0C1E"# + "\n" + #"{"event":"break-end","break":"long"}"#)
    }

    @Test func runningAShortcutDoesNotWaitForIt() throws {
        // The command would take a minute, so it can only still be running if the call came back without waiting.
        let process = try BreakShortcut.run(identifier: "6A3F0C1E", for: .started(.short),
                                            tool: tool("exec sleep 60")) { _ in }
        #expect(process.isRunning)
        process.terminate()
    }

    @Test func aShortcutThatFailsReportsWhatTheCommandSaid() async throws {
        // What `shortcuts run` says for a shortcut that has been deleted. It's what the log notes.
        let failure = try await runToTheEnd("""
            echo 'Error: The operation couldn’t be completed. Couldn’t find shortcut' >&2
            exit 1
            """)
        #expect(failure?.errorDescription == "Error: The operation couldn’t be completed. Couldn’t find shortcut")
    }

    @Test func aFailureThatTheCommandDoesNotExplainGivesItsStatus() async throws {
        // An empty line in the log would say nothing about why the shortcut didn't run.
        let failure = try await runToTheEnd("exit 3")
        #expect(failure?.errorDescription == "shortcuts exited with status 3.")
    }

    @Test func theListIsInTheOrderOfTheNames() throws {
        // The command lists the shortcuts as the Shortcuts app arranges them, newest first unless they're dragged
        // around, which is no order to look for one in a menu. The stand-in only answers the arguments that list
        // the shortcuts with their identifiers.
        let tool = tool("""
            [ "$*" = 'list --show-identifiers' ] || exit 64
            printf 'Start Focus (1)\nlog break (2)\nPause Music (3)\n'
            """)
        #expect(try BreakShortcut.list(tool: tool).map(\.name) == ["log break", "Pause Music", "Start Focus"])
    }

    @Test func aLongListDoesNotHoldUpTheCommand() {
        // Some 140 KB of names, more than a pipe holds. A list that waited for the command to exit before reading what
        // it printed would wait forever, as the command would wait for room in the pipe to print the rest.
        let tool = tool("""
            i=0
            while [ $i -lt 2000 ]; do
                echo "A shortcut with a name long enough to fill the pipe sooner, number $i (6A3F0C1E-$i)"
                i=$((i + 1))
            done
            """)
        // The list runs on another thread, so that one that waits forever fails the test rather than holds up the
        // run: a time limit can't stop a thread that's stuck in a read.
        let listing = Listing()
        DispatchQueue.global().async { listing.finish(try? BreakShortcut.list(tool: tool)) }
        #expect(listing.wait(seconds: 30)?.count == 2000)
    }

    @Test func aListThatFailsThrowsWhatTheCommandSaid() {
        // Settings then can't tell which shortcuts exist, so it mustn't take the failure for an empty list.
        let tool = tool("""
            echo 'Error: Shortcuts is unavailable' >&2
            exit 1
            """)
        #expect(throws: BreakShortcut.Failure(errorDescription: "Error: Shortcuts is unavailable")) {
            try BreakShortcut.list(tool: tool)
        }
    }
}
