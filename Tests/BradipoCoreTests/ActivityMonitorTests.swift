import AppKit
import BradipoCore
import Testing
@testable import bradipo

/// A regular app without having to bring one to the front of the Mac running the tests.
private final class RegularApp: NSRunningApplication, @unchecked Sendable {
    override var activationPolicy: NSApplication.ActivationPolicy { .regular }
    override var bundleIdentifier: String? { "example.game" }
    override var localizedName: String? { "Game" }
    override var processIdentifier: pid_t { 123 }
    var isInFullScreen = true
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

@MainActor @Test func samplesReadTheMicrophoneOnlyWhenACallCanMatter() {
    let workspace = NotificationCenter()
    var reads: [Set<String>] = []
    let monitor = ActivityMonitor(workspace: workspace, readMicrophone: { reads.append($0); return .microphone(nil) })
    // The Mac running the tests can be locked or its display asleep.
    workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    monitor.notePersonPresent()
    func sample(detectMeetings: Bool = true, pollForHolds: Bool = true) -> ActivityState {
        monitor.sample(detectMeetings: detectMeetings, includingCamera: false,
                       detectFullScreen: false, pollForHolds: pollForHolds)
    }

    #expect(sample(pollForHolds: false) == .active)
    #expect(sample(detectMeetings: false) == .active)
    #expect(reads.isEmpty)
    monitor.ignoredMicrophoneApps = ["example.recorder"]
    #expect(sample() == .meeting)
    #expect(reads == [["example.recorder"]])
    workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    #expect(sample() == .unavailable)
    #expect(reads.count == 1)
}

@MainActor @Test func samplesReadWindowsOnlyWhenFullScreenCanHoldABreak() {
    let workspace = NotificationCenter()
    var reads: [pid_t] = []
    let app = RegularApp()
    let monitor = ActivityMonitor(workspace: workspace, isInFullScreen: { pid in
        reads.append(pid)
        return app.isInFullScreen
    }, readMicrophone: { _ in .microphone(nil) })
    workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    monitor.notePersonPresent()
    app.activate(in: workspace)
    func sample(enabled: Bool = true, poll: Bool = true, meetings: Bool = false) -> ActivityState {
        monitor.sample(detectMeetings: meetings, includingCamera: false, detectFullScreen: enabled, pollForHolds: poll)
    }

    #expect(sample(enabled: false) == .active)
    #expect(sample(poll: false) == .active)
    monitor.appsHoldingBreaks = ["example.game"]
    #expect(sample() == .appInFront("Game"))
    monitor.appsHoldingBreaks = []
    #expect(reads.isEmpty)

    #expect(sample() == .fullScreen("Game"))
    #expect(sample(meetings: true) == .fullScreen("Game"))
    #expect(monitor.meetingCause == nil)
    // The game can leave full screen without another activation.
    app.isInFullScreen = false
    #expect(sample(meetings: true) == .meeting)
    #expect(reads == [app.processIdentifier, app.processIdentifier, app.processIdentifier])
    workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    #expect(sample() == .unavailable)
    #expect(reads.count == 3)
}

@MainActor @Test func fullScreenChecksVisibleWindowsOfTheAppInFrontEvenAboveTheMenuBar() {
    let display = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    func bounds(layer: Int, owner: pid_t = 123, alpha: Double = 1) -> CGRect? {
        let window: NSDictionary = [kCGWindowOwnerPID: owner, kCGWindowLayer: layer, kCGWindowAlpha: alpha,
                                    kCGWindowBounds: display.dictionaryRepresentation]
        return ActivityMonitor.visibleWindowBounds(window, for: 123)
    }

    #expect(bounds(layer: 0) == display)
    #expect(bounds(layer: NSWindow.Level.mainMenu.rawValue + 1) == display)
    #expect(bounds(layer: -1) == nil)
    #expect(bounds(layer: 0, owner: 456) == nil)
    #expect(bounds(layer: 0, alpha: 0) == nil)
}

@MainActor @Test func onlyAnAppWithAWindowAboveTheCoverKeepsTheKeyboard() {
    func keepsKeyboard(layers: [Int], owner: pid_t = 123, alpha: Double = 1) -> Bool {
        ActivityMonitor.hasWindowAboveBreakCover(123, windows: layers.map {
            [kCGWindowOwnerPID: owner, kCGWindowLayer: $0, kCGWindowAlpha: alpha,
             kCGWindowBounds: CGRect(x: 0, y: 100, width: 600, height: 60).dictionaryRepresentation]
        })
    }

    let cover = NSWindow.Level.breakCover.rawValue
    // An ordinary window, a floating one, and one level with the cover are all hidden by it.
    #expect(!keepsKeyboard(layers: []))
    #expect(!keepsKeyboard(layers: [NSWindow.Level.normal.rawValue, NSWindow.Level.floating.rawValue, cover]))
    #expect(keepsKeyboard(layers: [NSWindow.Level.normal.rawValue, cover + 1]))
    #expect(!keepsKeyboard(layers: [cover + 1], owner: 456))
    #expect(!keepsKeyboard(layers: [cover + 1], alpha: 0))
}

private func desktopIcons(on display: CGRect) -> NSDictionary {
    [kCGWindowLayer: CGWindowLevelForKey(.desktopIconWindow), kCGWindowBounds: display.dictionaryRepresentation]
}

@MainActor @Test func fullScreenBelowTheCameraHousingNeedsItsOwnSpace() {
    let display = CGRect(x: 0, y: 0, width: 1512, height: 982)
    func fills(_ frame: CGRect, windows: [NSDictionary] = []) -> Bool {
        ActivityMonitor.fillsScreen(frame, bounds: display, topInset: 32, menuBarHeight: 0, windows: windows)
    }

    let desktop = desktopIcons(on: display)
    #expect(fills(display, windows: [desktop]))
    let belowCamera = CGRect(x: 0, y: 33, width: 1512, height: 949)
    #expect(fills(belowCamera))
    #expect(!fills(belowCamera, windows: [desktop]))
    let aboveDock = CGRect(x: 0, y: 33, width: 1512, height: 874)
    #expect(!fills(aboveDock))
}

@MainActor @Test func fullScreenBelowTheMenuBarAllowsADesktopOnAnotherDisplay() {
    let display = CGRect(x: -1920, y: -300, width: 1920, height: 1080)
    let other = desktopIcons(on: CGRect(origin: .zero, size: display.size))
    func fills(_ frame: CGRect, windows: [NSDictionary]) -> Bool {
        ActivityMonitor.fillsScreen(frame, bounds: display, topInset: 0, menuBarHeight: 24, windows: windows)
    }

    #expect(fills(display, windows: [other]))
    #expect(!fills(display.offsetBy(dx: 20, dy: 0), windows: [other]))
    let belowMenu = CGRect(x: -1920, y: -276, width: 1920, height: 1056)
    #expect(fills(belowMenu, windows: [other]))
    #expect(!fills(belowMenu, windows: [other, desktopIcons(on: display)]))
    #expect(!fills(CGRect(x: -1920, y: -267, width: 1920, height: 1047), windows: [other]))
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
