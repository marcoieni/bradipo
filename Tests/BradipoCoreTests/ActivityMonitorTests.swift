import AppKit
import Testing
@testable import bradipo

/// A regular app without having to bring one to the front of the Mac running the tests.
private final class RegularApp: NSRunningApplication, @unchecked Sendable {
    override var activationPolicy: NSApplication.ActivationPolicy { .regular }
    override var bundleIdentifier: String? { "example.game" }
    private var hasQuit = false
    override dynamic var isTerminated: Bool { hasQuit }

    func activate(in workspace: NotificationCenter) {
        workspace.post(name: NSWorkspace.didActivateApplicationNotification, object: nil,
                       userInfo: [NSWorkspace.applicationUserInfoKey: self])
    }

    func quit() {
        willChangeValue(for: \.isTerminated)
        hasQuit = true
        didChangeValue(for: \.isTerminated)
    }
}

@MainActor @Test func switchingAppsOnlyTicksWhileAppsCanHoldBreaks() {
    let workspace = NotificationCenter()
    let monitor = ActivityMonitor(workspace: workspace)
    var ticks = 0
    monitor.onChange = { ticks += 1 }
    func activate(_ app: RegularApp) {
        app.activate(in: workspace)
        // A link still needs to know where to return the keyboard.
        #expect(monitor.appInFront === app)
    }

    activate(RegularApp())
    #expect(ticks == 0)
    monitor.appsHoldingBreaks = ["example.game"]
    activate(RegularApp())
    #expect(ticks == 1)
    monitor.appsHoldingBreaks = []
    activate(RegularApp())
    #expect(ticks == 1)

    workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    #expect(ticks == 2)
}

@MainActor @Test func audioListenersOnlyStayForSamplesThatCheckForAMeeting() {
    let workspace = NotificationCenter()
    let monitor = ActivityMonitor(workspace: workspace)
    // The Mac running the tests can be locked or its display asleep.
    workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    monitor.notePersonPresent()
    func sample(readDevices: Bool, detectMeetings: Bool = true) {
        _ = monitor.sample(detectMeetings: detectMeetings, includingCamera: false, readDevices: readDevices)
    }

    sample(readDevices: false)
    #expect(monitor.microphone == nil)
    // The open menu, a held break or its grace period can check every second. Keep the same listeners then.
    sample(readDevices: true)
    weak let listening = monitor.microphone
    #expect(listening != nil)
    sample(readDevices: true)
    #expect(monitor.microphone === listening)
    sample(readDevices: false)
    #expect(listening == nil)
    #expect(monitor.microphone == nil)

    monitor.ignoredMicrophoneApps = ["example.recorder"]
    sample(readDevices: true)
    #expect(monitor.microphone?.ignoredApps == ["example.recorder"])
    sample(readDevices: true, detectMeetings: false)
    #expect(monitor.microphone == nil)

    workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    sample(readDevices: true)
    #expect(monitor.microphone == nil)
}

@MainActor @Test(arguments: [false, true])
func choosingTheFirstAppAndClearingTheListUpdateTheQuitWatch(clearBeforeQuit: Bool) async {
    let workspace = NotificationCenter()
    let monitor = ActivityMonitor(workspace: workspace)
    let app = RegularApp()
    app.activate(in: workspace)
    monitor.appsHoldingBreaks = ["example.game"]
    if clearBeforeQuit { monitor.appsHoldingBreaks = [] }

    var ticks = 0
    monitor.onChange = { ticks += 1 }
    app.quit()
    // The quit observer queues its tick on the main actor.
    await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
    monitor.onChange = nil
    #expect(ticks == (clearBeforeQuit ? 0 : 1))
}
