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

/// How many files this process has open, which `/dev/fd` lists.
private func openFiles() throws -> Int {
    try FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count
}

/// What `work` returns or throws with only `count` descriptors free. The limit is the whole process's, so call it only
/// in the child process of an exit test.
private func result<Value>(withFreeDescriptors count: Int,
                           of work: () throws -> Value) throws -> Result<Value, any Error> {
    _ = Process() // Foundation can raise the limit when it first creates a Process.
    var limit = rlimit()
    try #require(getrlimit(RLIMIT_NOFILE, &limit) == 0)
    // Each file takes the lowest free descriptor, and others that are in use can lie between them.
    let free = (0..<count).map { _ in open("/dev/null", O_RDONLY) }
    let last = try #require(free.max())
    try #require(!free.contains(-1))
    free.forEach { close($0) }
    var reduced = limit
    reduced.rlim_cur = rlim_t(last) + 1
    try #require(setrlimit(RLIMIT_NOFILE, &reduced) == 0)
    let result = Result { try work() }
    try #require(setrlimit(RLIMIT_NOFILE, &limit) == 0)
    return result
}

/// Runs `BreakShortcut` against a stand-in for the `shortcuts` command: a shell script that each test writes.
@Suite(.timeLimit(.minutes(1)))
final class BreakShortcutCommandTests {
    private let folder: TemporaryFolder

    init() throws {
        folder = try TemporaryFolder()
    }

    /// A stand-in for `shortcuts` that runs `commands`.
    private func tool(_ commands: String) -> URL {
        folder.script("shortcuts", running: commands)
    }

    /// Runs a shortcut through a stand-in for `shortcuts` that runs `commands`, and waits until it has finished.
    ///
    /// - Returns: What went wrong, or nil.
    /// - Throws: If the run hasn't finished after 20 seconds, which fails the test.
    private func runToTheEnd(_ commands: String, identifier: String = "6A3F0C1E",
                             for event: BreakEvent = .started(.short)) throws -> BreakShortcut.Failure? {
        let ending = Handover<BreakShortcut.Failure?>()
        try BreakShortcut.run(identifier: identifier, for: event, tool: tool(commands)) { ending.finish($0) }
        return try #require(ending.wait(seconds: 20))
    }

    /// Lists the shortcuts through a stand-in for `shortcuts` that runs `commands`, as `listToTheEnd(tool:timeout:)`
    /// does.
    private func listToTheEnd(_ commands: String, timeout: TimeInterval = 60) throws -> Result<[Shortcut], any Error> {
        try listToTheEnd(tool: tool(commands), timeout: timeout)
    }

    /// Lists the shortcuts through the command at `tool`, on another thread, and waits until the list has finished. The
    /// command gets `timeout` seconds, by default more than the test waits, so that a list that doesn't finish fails
    /// the test, rather than has its command stopped into a failure that the test could take for the one it expects.
    ///
    /// - Returns: The shortcuts, or what the list threw.
    /// - Throws: If the list hasn't finished after 20 seconds, which fails the test.
    private func listToTheEnd(tool: URL, timeout: TimeInterval = 60) throws -> Result<[Shortcut], any Error> {
        let listing = Handover<Result<[Shortcut], any Error>>()
        // On a thread of its own rather than a dispatch queue's: with the tests running side by side on a machine with
        // few processors, the queue can have no thread to spare for longer than the test waits.
        Thread { listing.finish(Result { try BreakShortcut.list(tool: tool, timeout: timeout) }) }.start()
        return try #require(listing.wait(seconds: 20))
    }

    @Test func aShortcutRunsByItsIdentifierWithTheEventAsItsInput() throws {
        // The stand-in writes down each of its arguments on a line of its own, so that one argument can't pass for
        // two, and then what it reads, which is the shortcut's input. The identifier starts with a hyphen, as an
        // option does, which is why `--` comes before it as an argument of its own: it tells the command that no
        // options follow.
        let record = folder.url.appending(path: "record").path
        let failure = try runToTheEnd("""
            printf '%s\\n' "$@" > '\(record)'
            cat >> '\(record)'
            """, identifier: "-6A3F0C1E", for: .ended(.long))
        #expect(failure == nil)
        #expect(try String(contentsOfFile: record, encoding: .utf8)
            == "run\n--\n-6A3F0C1E\n" + #"{"event":"break-end","break":"long"}"#)
    }

    @Test func runningAShortcutDoesNotWaitForIt() throws {
        // The command would take a minute, so it can only still be running if the call came back without waiting.
        let process = try BreakShortcut.run(identifier: "6A3F0C1E", for: .started(.short),
                                            tool: tool("exec sleep 60")) { _ in }
        #expect(process.isRunning)
        process.terminate()
    }

    @Test static func failedShortcutLaunchesReleaseTheirPipes() async {
        await #expect(processExitsWith: .success) {
            let folder = try TemporaryFolder()
            let missing = folder.url.appending(path: "shortcuts")
            func failToLaunch() {
                autoreleasepool {
                    let error = #expect(throws: CocoaError.self) {
                        try BreakShortcut.run(identifier: "6A3F0C1E", for: .started(.short), tool: missing) { _ in }
                    }
                    #expect(error?.code == .fileNoSuchFile)
                }
            }
            failToLaunch() // Let Foundation open any files it needs on the first attempt.
            let before = try openFiles()
            for _ in 0..<10 { failToLaunch() }
            let after = try openFiles()
            #expect(after <= before)
        }
    }

    @Test static func aShortcutNeedsRoomForItsExitPipe() async {
        // Four free descriptors let the input and error pipes open, but even after closing the input's write end
        // there's only one left for the exit pipe.
        await #expect(processExitsWith: .success) {
            let fixture = try BreakShortcutCommandTests()
            let tool = fixture.tool("exit 0")
            let result = try result(withFreeDescriptors: 4) {
                try BreakShortcut.run(identifier: "6A3F0C1E", for: .started(.short), tool: tool) { _ in }
            }
            #expect(throws: POSIXError(.EMFILE)) { try result.get() }
        }
    }

    @Test static func aListNeedsRoomForItsPipes() async {
        // Settings would take an empty list to mean that the chosen shortcut is missing. One free descriptor is too
        // few for either pipe, and three let only the first one open.
        await #expect(processExitsWith: .success) {
            let fixture = try BreakShortcutCommandTests()
            let tool = fixture.tool("echo 'Pause Music (3)'")
            for count in [1, 3] {
                let listed = try result(withFreeDescriptors: count) { try BreakShortcut.list(tool: tool, timeout: 5) }
                #expect(throws: POSIXError(.EMFILE), "free descriptors: \(count)") { try listed.get() }
            }
        }
    }

    @Test func aShortcutThatSucceedsWhileItSaysSomethingIsNoFailure() throws {
        // A command can print a warning and still succeed. What it says counts only once its exit shows that something
        // went wrong, so the warning mustn't make this a failure.
        let failure = try runToTheEnd("""
            echo 'Warning: Something worth noting' >&2
            exit 0
            """)
        #expect(failure == nil)
    }

    @Test func aShortcutThatFailsReportsWhatTheCommandSaid() throws {
        // What `shortcuts run` says for a shortcut that has been deleted. It's what the log notes.
        let failure = try runToTheEnd("""
            echo 'Error: The operation couldn’t be completed. Couldn’t find shortcut' >&2
            exit 1
            """)
        #expect(failure?.errorDescription == "Error: The operation couldn’t be completed. Couldn’t find shortcut")
    }

    @Test func aShortcutReportsItsFailureEvenIfADescendantKeepsStandardErrorOpen() throws {
        let ending = Handover<BreakShortcut.Failure?>()
        try BreakShortcut.run(identifier: "6A3F0C1E", for: .started(.short), tool: tool("""
            sleep 5 &
            echo 'Error: Something went wrong' >&2
            exit 1
            """)) { ending.finish($0) }
        let failure = try #require(ending.wait(seconds: 2.5))
        #expect(failure?.errorDescription == "Error: Something went wrong")
    }

    @Test func closingStandardErrorDoesNotFinishAShortcut() throws {
        let failure = try runToTheEnd("""
            exec 2>&-
            sleep 0.1
            exit 7
            """)
        #expect(failure?.errorDescription == "shortcuts exited with status 7.")
    }

    @Test func aFailureThatTheCommandDoesNotExplainGivesItsStatus() throws {
        // An empty line in the log would say nothing about why the shortcut didn't run.
        let failure = try runToTheEnd("exit 3")
        #expect(failure?.errorDescription == "shortcuts exited with status 3.")
    }

    @Test func aCommandThatASignalStoppedSaysSo() throws {
        // The status is then the signal's number, which as an exit status would read as a failure that the command
        // reported itself.
        let failure = try runToTheEnd("kill -KILL $$")
        #expect(failure?.errorDescription == "shortcuts was stopped by signal 9.")
    }

    @Test func aShortcutThatSaysMoreThanAPipeHoldsStillFinishes() throws {
        // Some 200 KB of errors, more than a pipe holds. Were they read only once the command had exited, it would
        // wait forever for room in the pipe to say the rest, and so never exit.
        let failure = try runToTheEnd("""
            yes 'Error: Something went wrong' | head -c 200000 >&2
            exit 1
            """)
        let said = try #require(failure?.errorDescription)
        // The log notes what was said first, and only the first 4 KB of it.
        #expect(said.hasPrefix("Error: Something went wrong\nError: Something went wrong\n"))
        #expect(said.utf8.count <= 4096)
    }

    @Test func theListIsInTheOrderOfTheNames() throws {
        // The command lists the shortcuts as the Shortcuts app arranges them, newest first unless they're dragged
        // around, which is no order to look for one in a menu. The stand-in only answers the arguments that list
        // the shortcuts with their identifiers, checked one by one so that one argument can't pass for two.
        let listed = try listToTheEnd("""
            [ $# -eq 2 ] && [ "$1" = list ] && [ "$2" = --show-identifiers ] || exit 64
            printf 'Start Focus (1)\nlog break (2)\nPause Music (3)\n'
            """)
        #expect(try listed.get().map(\.name) == ["log break", "Pause Music", "Start Focus"])
    }

    @Test func aLongListDoesNotHoldUpTheCommand() throws {
        // Some 140 KB of names, more than a pipe holds. A list that waited for the command to exit before reading what
        // it printed would wait forever, as the command would wait for room in the pipe to print the rest.
        let listed = try listToTheEnd("""
            i=0
            while [ $i -lt 2000 ]; do
                echo "A shortcut with a name long enough to fill the pipe sooner, number $i (6A3F0C1E-$i)"
                i=$((i + 1))
            done
            """)
        #expect(try listed.get().count == 2000)
    }

    @Test func aListThatSaysMoreThanAPipeHoldsStillFinishes() throws {
        // Some 200 KB of errors, more than a pipe holds. A list that read them only once it had read all that the
        // command printed, which ends only as it exits, would wait forever, as the command would wait for room in the
        // pipe to say the rest.
        let listed = try listToTheEnd("""
            printf '%04096d' 0 >&2
            yes 'further diagnostics' | head -c 200000 >&2
            exit 1
            """)
        let error = #expect(throws: BreakShortcut.Failure.self) { try listed.get() }
        // Only the first 4 KB belong in the log, even though the rest had to be drained.
        #expect(error?.errorDescription == String(repeating: "0", count: 4096))
    }

    @Test func aListThatDoesNotAnswerIsStopped() throws {
        // Settings starts no list while one is under way, so a command that never answered would keep it from ever
        // listing the shortcuts again. The stand-in ignores SIGTERM, so only a signal that it can't ignore stops it.
        // Both pipes reach EOF before the command exits, so waiting for the exit needs the same deadline.
        // It waits in short sleeps, so that nothing it started outlives it for long, as a long `sleep` would go on
        // after the stand-in is killed. It gives up after some 30 seconds, so a regression doesn't leave it running,
        // but the test has failed by then.
        let listed = try listToTheEnd("""
            exec 1>&- 2>&-
            trap '' TERM
            i=0
            while [ $i -lt 300 ]; do sleep 0.1; i=$((i + 1)); done
            """, timeout: 0.5)
        let tookTooLong = "shortcuts didn't list the shortcuts within 0.5 seconds."
        #expect(throws: BreakShortcut.Failure(errorDescription: tookTooLong)) { try listed.get() }
    }

    @Test func aListThatTimesOutFailsHoweverTheCommandEnds() throws {
        // The stand-in exits with success when told to stop with SIGTERM, having listed nothing. Taken for a list,
        // that would have Settings say the chosen shortcut is missing. It waits in short sleeps, which end soon after
        // it's killed, and gives up after some 30 seconds, so a regression doesn't leave it running.
        let listed = try listToTheEnd("""
            trap 'exit 0' TERM
            i=0
            while [ $i -lt 300 ]; do sleep 0.1; i=$((i + 1)); done
            """, timeout: 0.5)
        let tookTooLong = "shortcuts didn't list the shortcuts within 0.5 seconds."
        #expect(throws: BreakShortcut.Failure(errorDescription: tookTooLong)) { try listed.get() }
    }

    @Test func aListThatTimesOutDoesNotWaitForWhatItsCommandStarted() throws {
        // A program that the command starts gets its pipes as well, and can hold them open after the command is gone.
        // The list reads the pipes to their end, which would then come only as that program ends, here after some 5
        // seconds. The stand-in starts such a program and then waits to be killed, as one that never answers would.
        // It's killed at the deadline, so its own wait never ends the list. Before it waits, it writes down its own
        // process identifier, which `exec` keeps, and then the program's, so that the test can look for each.
        let record = folder.url.appending(path: "record").path
        let started = ContinuousClock.now
        let listed = try listToTheEnd("""
            sleep 5 &
            echo "$$ $!" > '\(record)'
            exec sleep 30
            """, timeout: 0.5)
        let tookTooLong = "shortcuts didn't list the shortcuts within 0.5 seconds."
        #expect(throws: BreakShortcut.Failure(errorDescription: tookTooLong)) { try listed.get() }
        // Settings starts no list while one is under way, so the deadline has to end the list, not only its command.
        // The bound leaves time for a busy machine, and is still well short of the program's end.
        #expect(ContinuousClock.now - started < .seconds(2.5))
        let identifiers = try String(contentsOfFile: record, encoding: .utf8).split(whereSeparator: \.isWhitespace)
            .compactMap { pid_t($0) }
        try #require(identifiers.count == 2)
        let (command, program) = (identifiers[0], identifiers[1])
        // The list ends only once its command has, so that Settings never has two running. `Process` calls the
        // termination handler only once it has reaped the command, so not even a zombie is left for `kill` to find.
        // `errno` is read before `#expect`, which could change it.
        let commandIsGone = kill(command, 0) == -1 && errno == ESRCH
        #expect(commandIsGone)
        // The program is still running, so the pipes were still open as the list came back. Had it ended sooner, they
        // would have closed with it, and the test could pass with a list that waits for them.
        #expect(kill(program, 0) == 0)
        // While the program still holds its write ends, Settings can refresh again.
        let listedAgain = try listToTheEnd("echo 'Pause Music (3)'")
        #expect(try listedAgain.get().map(\.name) == ["Pause Music"])
    }

    @Test static func repeatedTimeoutsReleaseTheirPipesWhileDescendantsAreAlive() async {
        // Count descriptors in a fresh process, where other tests cannot open or close files between measurements.
        await #expect(processExitsWith: .success) {
            let fixture = try BreakShortcutCommandTests()
            _ = try BreakShortcut.list(tool: fixture.tool("exit 0"))
            let record = fixture.folder.url.appending(path: "descendants")
            let tool = fixture.tool("""
                sleep 30 &
                echo $! >> '\(record.path)'
                exit 0
                """)
            let before = try openFiles()
            // Even a successful command leaves an incomplete list if its pipes never reach EOF.
            let timeout = BreakShortcut.Failure(errorDescription: "shortcuts didn't list the shortcuts within 0.5 seconds.")
            for _ in 0..<4 {
                #expect(throws: timeout) { try BreakShortcut.list(tool: tool, timeout: 0.5) }
            }
            let descendants = try String(contentsOf: record, encoding: .utf8).split(whereSeparator: \.isWhitespace)
                .compactMap { pid_t($0) }
            defer { for pid in descendants { kill(pid, SIGTERM) } }
            #expect(descendants.count == 4)
            for pid in descendants { #expect(kill(pid, 0) == 0) }
            let after = try openFiles()
            #expect(after <= before)
        }
    }

    @Test func aListThatFailsThrowsWhatTheCommandSaid() throws {
        // Settings then can't tell which shortcuts exist, so it mustn't take the failure for an empty list.
        let listed = try listToTheEnd("""
            echo 'Error: Shortcuts is unavailable' >&2
            exit 1
            """)
        #expect(throws: BreakShortcut.Failure(errorDescription: "Error: Shortcuts is unavailable")) { try listed.get() }
    }

    @Test func aListWhoseCommandCannotStartThrowsWhy() throws {
        // A list whose command never started could come back empty, or wait for the command to finish. Settings then
        // can't tell which shortcuts exist, so it mustn't take the failure for an empty list. There's no command at
        // the path, which `Process` reports.
        let listed = try listToTheEnd(tool: folder.url.appending(path: "shortcuts"))
        let error = #expect(throws: CocoaError.self) { try listed.get() }
        #expect(error?.code == .fileNoSuchFile)
    }

    @Test func listingAgainAndAgainOnOneThreadKeepsNoFilesOpen() throws {
        // Unless it's given a termination handler, `Process` announces a command's exit on the run loop of the thread
        // that started it, which keeps the command and its pipes until it runs, or until the thread ends. And handing
        // the pipes to `Process` autoreleases them on the thread that lists, which holds them open until it empties
        // its autorelease pool. A dispatch queue's thread can list again and again without doing either, and each list
        // that left its two pipes open there would bring bradipo closer to opening no more files. So the lists here all
        // run on one thread, which ends only once the files are counted, and which empties no pool between them: only
        // `list` itself can let go of each one's pipes.
        let tool = tool("echo 'Pause Music (3)'")
        let before = try openFiles()
        let listing = Handover<(listed: Int, after: Int?)>()
        Thread {
            var listed = 0
            for _ in 0..<50 {
                if (try? BreakShortcut.list(tool: tool))?.count == 1 { listed += 1 }
            }
            listing.finish((listed, try? openFiles()))
        }.start()
        let (listed, after) = try #require(listing.wait(seconds: 20))
        // A list whose command never started would have no pipes to keep, and could pass for one that kept none.
        #expect(listed == 50)
        // Kept open, the pipes would add 100 files. The tests that run meanwhile open a few of their own, which may
        // still be open as the files are counted.
        #expect(try #require(after) - before < 30)
    }
}
