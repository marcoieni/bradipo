import BradipoCore
import Foundation
import Testing

final class BreakScriptTests {
    private let files = FileManager.default
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

    init() throws {
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    deinit { try? files.removeItem(at: folder) }

    /// The path of a new file in the folder, which is executable unless it's told not to be.
    private func file(_ name: String, _ text: String, executable: Bool = true) -> String {
        let path = folder.appending(path: name).path
        #expect(files.createFile(atPath: path, contents: Data(text.utf8),
                                 attributes: [.posixPermissions: executable ? 0o755 : 0o644]))
        return path
    }

    /// What a shell script that runs for `event` prints with `command`, read once the script has finished.
    private func output(of command: String, for event: BreakEvent) throws -> String {
        let output = folder.appending(path: "output").path
        let script = file("script", "#!/bin/sh\n\(command) > '\(output)'\n")
        try BreakScript.run(atPath: script, for: event).waitUntilExit()
        return try String(contentsOfFile: output, encoding: .utf8)
    }

    @Test func aScriptIsToldItsEventAndTheKindOfBreak() throws {
        // People's scripts read these names and values, so they're spelled out here rather than taken from the code.
        // Each event comes with each kind of break. With only a long start and a short end, code that called every
        // start long and every end short would pass.
        let command = #"echo "$BRADIPO_EVENT $BRADIPO_BREAK""#
        #expect(try output(of: command, for: .started(.short)) == "break-start short\n")
        #expect(try output(of: command, for: .started(.long)) == "break-start long\n")
        #expect(try output(of: command, for: .ended(.short)) == "break-end short\n")
        #expect(try output(of: command, for: .ended(.long)) == "break-end long\n")
    }

    @Test func aScriptKeepsTheEnvironmentOfTheProcessThatRunsIt() throws {
        // The event comes on top of the environment rather than in its place, so a script still has a PATH to find
        // its commands on.
        let path = try #require(ProcessInfo.processInfo.environment["PATH"])
        #expect(try output(of: #"echo "$PATH""#, for: .started(.short)) == "\(path)\n")
    }

    @Test func runningAScriptDoesNotWaitForIt() throws {
        // The script would take a minute, so it can only still be running if the call came back without waiting.
        let process = try BreakScript.run(atPath: file("script", "#!/bin/sh\nexec sleep 60\n"), for: .started(.short))
        #expect(process.isRunning)
        process.terminate()
    }

    @Test func aFileThatIsMissingOrNotExecutableIsAProblem() {
        #expect(BreakScript.problem(atPath: folder.appending(path: "missing").path) == .missing)
        #expect(BreakScript.problem(atPath: file("plain", "#!/bin/sh\n", executable: false)) == .notExecutable)
        #expect(BreakScript.problem(atPath: file("script", "#!/bin/sh\n")) == nil)
    }

    @Test func aFileThatCanNotRunThrowsItsProblem() {
        // `Process` says of both files that they don't exist, which would send someone looking for a file that's
        // there.
        #expect(throws: BreakScript.Problem.missing) {
            try BreakScript.run(atPath: folder.appending(path: "missing").path, for: .started(.short))
        }
        #expect(throws: BreakScript.Problem.notExecutable) {
            try BreakScript.run(atPath: file("plain", "#!/bin/sh\n", executable: false), for: .started(.short))
        }
    }

    @Test func aScriptWithoutAShebangLineFailsToRun() {
        // The file is run directly rather than by a shell, which would take it for a list of commands. Nothing about
        // the file shows that before it runs, as a program has no such line either.
        let script = file("script", "echo hello\n")
        #expect(BreakScript.problem(atPath: script) == nil)
        #expect(throws: (any Error).self) { try BreakScript.run(atPath: script, for: .started(.short)) }
    }

    @Test func aFolderFailsToRun() {
        // Settings doesn't let a folder or an app be chosen, so only a path that's saved by hand names one. Nothing
        // looks for one before it runs, as the file manager counts a folder that can be opened as executable. The
        // launch has to fail with an error, which the app logs.
        #expect(throws: (any Error).self) { try BreakScript.run(atPath: folder.path, for: .started(.short)) }
    }
}
