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

/// A workspace whose apps open and quit as the tests say.
private final class RunningApps: NSWorkspace, @unchecked Sendable {
    private var apps: [NSRunningApplication] = []
    override dynamic var runningApplications: [NSRunningApplication] { apps }

    func set(_ apps: [NSRunningApplication]) {
        willChangeValue(for: \.runningApplications)
        self.apps = apps
        didChangeValue(for: \.runningApplications)
    }
}

/// An app that's never in front, as one without an icon in the Dock.
private final class OtherApp: NSRunningApplication, @unchecked Sendable {
    private let id: String
    override var activationPolicy: NSApplication.ActivationPolicy { .accessory }
    override var bundleIdentifier: String? { id }
    override var localizedName: String? { id }
    override var isTerminated: Bool { false }

    init(_ id: String) { self.id = id }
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

// Without its ID, a display would never count as filled, and its banner would lose the place saved for it.
@MainActor @Test func eachDisplayHasTheIDThatAppKitGivesIt() {
    for screen in NSScreen.screens {
        #expect(screen.displayID != nil)
        if #available(macOS 26, *) { #expect(screen.displayID == screen.cgDirectDisplayID) }
    }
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

/// Lets the ticks that an app opening or quitting queued on the main actor run.
private func queuedTicks() async {
    await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
}

@MainActor @Test func aChosenAppHoldsBreaksFromOpeningToTheLastCopyQuitting() async {
    let workspace = NotificationCenter()
    let apps = RunningApps()
    // Open before bradipo is.
    let other = OtherApp("example.editor")
    let (first, second) = (OtherApp("example.recorder"), OtherApp("example.recorder"))
    apps.set([other, first])
    let monitor = ActivityMonitor(workspace: workspace, runningApps: apps)
    workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    monitor.notePersonPresent()
    // The app really in front of the Mac running the tests could quit meanwhile, which ticks too.
    RegularApp().activate(in: workspace)
    func sample() -> ActivityState {
        monitor.sample(detectMeetings: false, includingCamera: false, detectFullScreen: false, pollForHolds: false)
    }
    var ticks = 0
    monitor.onChange = { ticks += 1 }

    // Neither the switch nor a choice holds a break without the other, or watches apps open and quit.
    monitor.appsHoldingBreaks = ["example.recorder"]
    #expect(sample() == .active)
    monitor.appsHoldingBreaks = []
    monitor.holdsBreaksWhileAppsAreOpen = true
    #expect(sample() == .active)
    apps.set([other, first])
    await queuedTicks()
    #expect(ticks == 0)

    monitor.appsHoldingBreaks = ["example.recorder"]
    #expect(sample() == .appOpen("example.recorder"))
    // Each copy that opens or quits ticks, and the last one lets go of the break. Other apps do neither.
    apps.set([other, first, second])
    await queuedTicks()
    #expect(ticks == 1)
    apps.set([first, second])
    await queuedTicks()
    #expect(ticks == 1)
    apps.set([second])
    await queuedTicks()
    #expect(ticks == 2)
    #expect(sample() == .appOpen("example.recorder"))
    apps.set([])
    await queuedTicks()
    #expect(ticks == 3)
    #expect(sample() == .active)

    apps.set([first])
    await queuedTicks()
    #expect(sample() == .appOpen("example.recorder"))
    monitor.holdsBreaksWhileAppsAreOpen = false
    #expect(sample() == .active)
    apps.set([])
    await queuedTicks()
    #expect(ticks == 4)
}

@MainActor @Test func turningTheSwitchOffLetsGoOfAnAppThatJustOpened() async {
    let workspace = NotificationCenter()
    let apps = RunningApps()
    let monitor = ActivityMonitor(workspace: workspace, runningApps: apps)
    workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    monitor.notePersonPresent()
    monitor.appsHoldingBreaks = ["example.recorder"]
    monitor.holdsBreaksWhileAppsAreOpen = true

    apps.set([OtherApp("example.recorder")])
    monitor.holdsBreaksWhileAppsAreOpen = false
    // The app's tick was queued before the switch went off, and nothing would notice the app quitting after it.
    await queuedTicks()
    #expect(monitor.sample(detectMeetings: false, includingCamera: false, detectFullScreen: false,
                           pollForHolds: false) == .active)
}

@MainActor @Test func whatKeepsABreakFromStartingByHandIsReportedBeforeAnOpenApp() {
    let workspace = NotificationCenter()
    let apps = RunningApps()
    let game = RegularApp()
    apps.set([OtherApp("example.recorder"), game])
    // Ignoring the app on the microphone ends the meeting.
    let monitor = ActivityMonitor(workspace: workspace, runningApps: apps, isInFullScreen: { _ in game.isInFullScreen },
                                  readMicrophone: { $0.isEmpty ? .microphone(nil) : nil })
    workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
    monitor.notePersonPresent()
    game.activate(in: workspace)
    monitor.appsHoldingBreaks = ["example.recorder"]
    monitor.holdsBreaksWhileAppsAreOpen = true
    func sample(poll: Bool = true) -> ActivityState {
        monitor.sample(detectMeetings: true, includingCamera: false, detectFullScreen: true, pollForHolds: poll)
    }

    #expect(sample() == .fullScreen("Game"))
    game.isInFullScreen = false
    #expect(sample() == .meeting)
    monitor.ignoredMicrophoneApps = ["example.call"]
    #expect(sample() == .appOpen("example.recorder"))
    // An open app needs no poll, so a tick before the deadline knows of it too.
    #expect(sample(poll: false) == .appOpen("example.recorder"))
    // A chosen app that's in front is more than open.
    monitor.appsHoldingBreaks = ["example.recorder", "example.game"]
    #expect(sample() == .appInFront("Game"))
    workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    #expect(sample() == .unavailable)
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
    await queuedTicks()
    monitor.onChange = nil
    #expect(ticks == (clearBeforeQuit ? 0 : 1))
}
