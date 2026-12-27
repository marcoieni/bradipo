import BradipoCore
import Foundation
import Testing

/// A reference to an object that doesn't keep it, so that a test can tell whether anything else does.
private struct Weak<Object: AnyObject> {
    weak var object: Object?
}

final class BreakScriptTests {
    private let folder: TemporaryFolder

    init() throws {
        folder = try TemporaryFolder()
    }

    /// The path of a new file in the folder, which is executable unless it's told not to be.
    private func file(_ name: String, _ text: String, executable: Bool = true) -> String {
        folder.file(name, text, executable: executable).path
    }

    /// The path of a new shell script in the folder that runs `commands`, by default none.
    private func script(_ commands: String = "") -> String {
        folder.script("script", running: commands).path
    }

    /// What a shell script that runs for `event` prints with `command`, read once the script has finished.
    private func output(of command: String, for event: BreakEvent) throws -> String {
        let output = folder.url.appending(path: "output").path
        let script = script("\(command) > '\(output)'")
        try BreakScript.run(atPath: script, for: event).waitUntilExit()
        return try String(contentsOfFile: output, encoding: .utf8)
    }

    /// How a shell script that runs `commands` fails, read once it has finished.
    ///
    /// - Returns: The failure, or nil if the script succeeded.
    /// - Throws: If the script hasn't finished after 20 seconds, which fails the test.
    private func failure(of commands: String) throws -> BreakScript.Failure? {
        let ending = Handover<BreakScript.Failure?>()
        try BreakScript.run(atPath: script(commands), for: .started(.short)) {
            ending.finish($0)
        }
        return try #require(ending.wait(seconds: 20))
    }

    @Test func aScriptThatSucceedsIsNoFailure() throws {
        #expect(try failure(of: "exit 0") == nil)
    }

    @Test func aScriptThatFailsAsItRunsGivesItsStatus() throws {
        // The script started, so nothing was thrown, and what it says is discarded. Without the status, the log would
        // have nothing to say about it.
        #expect(try failure(of: "exit 7")?.errorDescription == "The script exited with status 7.")
    }

    @Test func aScriptThatASignalStoppedSaysSo() throws {
        // The status is then the signal's number, which as an exit status would read as a failure that the script
        // reported itself.
        #expect(try failure(of: "kill -KILL $$")?.errorDescription == "The script was stopped by signal 9.")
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
        let process = try BreakScript.run(atPath: script("exec sleep 60"), for: .started(.short))
        #expect(process.isRunning)
        process.terminate()
    }

    @Test func aScriptStartedOnADispatchQueueIsLetGoOnceItHasFinished() throws {
        // The app starts scripts on a dispatch queue and keeps nothing of them. Here the queue's thread waits until the
        // test has looked, as one that ended would let the scripts go even without a termination handler.
        let script = script()
        // Written on the queue before `launched` signals, and read only after it has.
        nonisolated(unsafe) var started: [Weak<Process>] = []
        let launched = DispatchSemaphore(value: 0)
        let looked = DispatchSemaphore(value: 0)
        // However the test ends, such as with a `#require` that fails, so that the queue's thread doesn't wait forever.
        defer { looked.signal() }
        DispatchQueue(label: "scripts").async {
            for _ in 0..<10 {
                // A pool for each script keeps anything autoreleased as it starts from passing for the script being
                // kept, as the block doesn't end until the test has looked.
                autoreleasepool {
                    if let process = try? BreakScript.run(atPath: script, for: .started(.short)) {
                        started.append(Weak(object: process))
                    }
                }
            }
            launched.signal()
            looked.wait()
        }
        // With the tests running side by side, the queue can be slow to find a thread for the block.
        try #require(launched.wait(timeout: .now() + 20) == .success)
        // A script that failed to start would have nothing to keep, and could pass for one that was let go.
        #expect(started.count == 10)
        // The scripts exit as soon as they start, and each is let go just after, on another thread, so the test looks
        // until they all have been. The deadline fails a regression rather than having it wait forever.
        let deadline = Date.now + 10
        while started.contains(where: { $0.object != nil }), Date.now < deadline {
            Thread.sleep(forTimeInterval: 0.01)
        }
        #expect(started.filter { $0.object != nil }.count == 0)
    }

    @Test func aFileThatIsMissingOrNotExecutableIsAProblem() {
        #expect(BreakScript.problem(atPath: folder.url.appending(path: "missing").path) == .missing)
        #expect(BreakScript.problem(atPath: file("plain", "#!/bin/sh\n", executable: false)) == .notExecutable)
        #expect(BreakScript.problem(atPath: script()) == nil)
    }

    @Test func aFileThatCanNotRunThrowsItsProblem() {
        // `Process` says of both files that they don't exist, which would send someone looking for a file that's
        // there.
        #expect(throws: BreakScript.Problem.missing) {
            try BreakScript.run(atPath: folder.url.appending(path: "missing").path, for: .started(.short))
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

    @Test func aFolderIsAMissingFile() {
        // Settings doesn't let a folder or an app be chosen, but one can take the place of the chosen file. The file
        // manager counts a folder that can be opened as executable, and there's still no file to run.
        #expect(BreakScript.problem(atPath: folder.url.path) == .missing)
        #expect(throws: BreakScript.Problem.missing) {
            try BreakScript.run(atPath: folder.url.path, for: .started(.short))
        }
    }

    @Test func aLinkIsWhatItLeadsTo() throws {
        func link(_ name: String, to destination: String) throws -> String {
            let link = folder.url.appending(path: name).path
            try FileManager.default.createSymbolicLink(atPath: link, withDestinationPath: destination)
            return link
        }
        #expect(BreakScript.problem(atPath: try link("to-script", to: script())) == nil)
        #expect(BreakScript.problem(atPath: try link("to-folder", to: folder.url.path)) == .missing)
    }
}
