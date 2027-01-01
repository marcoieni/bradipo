import AppKit
import AVFoundation
import BradipoCore
import CoreGraphics

@MainActor
final class ActivityMonitor {
    var onChange: (() -> Void)?
    /// What made the last sample a meeting.
    private(set) var meetingCause: MeetingCause?
    /// Identifiers of apps whose microphone use isn't a meeting. Ignoring them doesn't cover the camera.
    var ignoredMicrophoneApps: Set<String> = []
    /// Identifiers of the apps that hold a due break while they're in front.
    var appsHoldingBreaks: Set<String> = [] {
        didSet {
            // The first choice can be the app already in front. Watch for it quitting from then on.
            if appsHoldingBreaks.isEmpty != oldValue.isEmpty { observeAppInFront() }
            if appsHoldingBreaks != oldValue { observeOpenApps() }
        }
    }
    /// Whether those apps also hold a due break while they're open without being in front.
    var holdsBreaksWhileAppsAreOpen = false {
        didSet { if holdsBreaksWhileAppsAreOpen != oldValue { observeOpenApps() } }
    }
    /// The apps that hold breaks by being open, with an entry for each copy that's running, so that a break waits for
    /// the last one to quit. They needn't have an icon in the Dock.
    private var openAppsHoldingBreaks: [NSRunningApplication] = []
    private var openAppsObservation: NSKeyValueObservation?
    /// The app in front, which is the regular app that was activated last. Launchers such as Raycast, and menu-bar
    /// apps such as bradipo, are accessory apps: one that opens over an app leaves that app in front, and it's the
    /// app that gets the keyboard back after a link.
    private(set) var appInFront: NSRunningApplication? {
        // The observation doesn't keep the app alive, and ending it after the app has gone away crashes.
        willSet { appInFrontObservation?.invalidate() }
        didSet { observeAppInFront() }
    }
    private var appInFrontObservation: NSKeyValueObservation?

    private lazy var cameras = AVCaptureDevice.DiscoverySession(
        deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera, .deskViewCamera],
        mediaType: .video,
        position: .unspecified
    )
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []
    private let runningApps: NSWorkspace
    private let isInFullScreen: @MainActor (pid_t) -> Bool
    private let readMicrophone: @MainActor (Set<String>) -> MeetingCause?
    private var systemAsleep = false
    private var screensAsleep = CGDisplayIsAsleep(CGMainDisplayID()) != 0
    private var sessionSwitches = SessionSwitches()
    private var screenLocked = false
    /// A screen saver that is already running at launch isn't detected.
    private var screenSaverRunning = false

    /// - Parameters:
    ///   - runningApps: Lists the open apps, and reports a change to them by KVO.
    ///   - isInFullScreen: Whether a window of the given process fills a display.
    ///   - readMicrophone: Finds a meeting on the microphone, given the identifiers of the ignored apps.
    init(workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
         runningApps: NSWorkspace = .shared,
         isInFullScreen: @escaping @MainActor (pid_t) -> Bool = ActivityMonitor.hasFullScreenWindow,
         readMicrophone: @escaping @MainActor (Set<String>) -> MeetingCause? = MicrophoneMonitor().meetingCause) {
        self.runningApps = runningApps
        self.isInFullScreen = isInFullScreen
        self.readMicrophone = readMicrophone
        observe(NSWorkspace.willSleepNotification, in: workspace) { $0.systemAsleep = true }
        observe(NSWorkspace.didWakeNotification, in: workspace) { $0.systemAsleep = false; $0.returned() }
        observe(NSWorkspace.screensDidSleepNotification, in: workspace) { $0.screensAsleep = true }
        observe(NSWorkspace.screensDidWakeNotification, in: workspace) { $0.screensAsleep = false; $0.returned() }
        observe(NSWorkspace.sessionDidResignActiveNotification, in: workspace) { $0.sessionSwitches.resignedActive() }
        observe(NSWorkspace.sessionDidBecomeActiveNotification, in: workspace) {
            $0.sessionSwitches.becameActive()
            $0.returned()
        }
        // Unlike the other observers, this one needs what its notification says.
        let activation = workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil,
                                               queue: .main) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                guard let self, let app, app.activationPolicy == .regular else { return }
                // Remember where to return the keyboard even when no app can hold a break.
                self.appInFront = app
                if !self.appsHoldingBreaks.isEmpty { self.onChange?() }
            }
        }
        observers.append((workspace, activation))
        // Read after registering, so a switch in between still arrives as a notification, and before the app runs,
        // so that a link that launches bradipo knows the app it came from. A launcher or a menu-bar app can be
        // frontmost then, and the app it opened over still owns the menu bar.
        appInFront = [NSWorkspace.shared.frontmostApplication, NSWorkspace.shared.menuBarOwningApplication]
            .compactMap(\.self).first { $0.activationPolicy == .regular }
        // The screen can lock or show the screen saver while the display stays on.
        let distributed = DistributedNotificationCenter.default()
        observe(.init("com.apple.screenIsLocked"), in: distributed) { $0.screenLocked = true }
        observe(.init("com.apple.screenIsUnlocked"), in: distributed) { $0.screenLocked = false; $0.screenSaverRunning = false }
        observe(.init("com.apple.screensaver.didstart"), in: distributed) { $0.screenSaverRunning = true }
        observe(.init("com.apple.screensaver.didstop"), in: distributed) { $0.screenSaverRunning = false }

        // Reading after registering means a change in between still arrives as a notification.
        let session = Self.currentSession()
        sessionSwitches.launched(onConsole: session.onConsole)
        screenLocked = session.screenLocked
    }

    isolated deinit {
        for observer in observers { observer.center.removeObserver(observer.token) }
        // As when another app comes to the front, the observation ends before the app can go away.
        appInFrontObservation?.invalidate()
    }

    /// Time away and apps chosen to hold breaks are checked every time. Only `pollForHolds` checks the windows
    /// and devices, as full screen and meetings can end without a notification.
    /// Without `includingCamera`, it leaves the camera out and doesn't set up the camera's session.
    func sample(detectMeetings: Bool, includingCamera: Bool, detectFullScreen: Bool, pollForHolds: Bool) -> ActivityState {
        // Setting up the camera session can take a second, which the first read would otherwise wait for.
        if detectMeetings && includingCamera { _ = cameras }
        meetingCause = nil
        if systemAsleep || screensAsleep || sessionSwitches.isAway || screenLocked || screenSaverRunning {
            return .unavailable
        }
        // A chosen app holds the break even after leaving full screen, so it takes precedence. An app that quit
        // isn't in front, even before another app is activated (see `observeAppInFront`).
        if let running = appInFront, !running.isTerminated {
            if !appsHoldingBreaks.isEmpty, let app = NamedApp(running), appsHoldingBreaks.contains(app.id) {
                return .appInFront(app.name)
            }
            if pollForHolds, detectFullScreen, let name = running.localizedName, isInFullScreen(running.processIdentifier) {
                return .fullScreen(name)
            }
        }
        // An app that's only open comes last. Full screen and a meeting also keep a break from starting by hand, which
        // it doesn't, so reporting it in their place would let one start during a call.
        let openApp = openAppsHoldingBreaks.lazy.filter { !$0.isTerminated }.compactMap(NamedApp.init).first
        let withoutMeeting = openApp.map { ActivityState.appOpen($0.name) } ?? .active
        guard detectMeetings, pollForHolds else { return withoutMeeting }
        // The camera check is cheap once its session is set up, so let it skip the Core Audio reads behind the
        // microphone check.
        // There's no public way to learn which app uses the camera, so ignoring an app can't cover it.
        if includingCamera && cameras.devices.contains(where: \.isInUseByAnotherApplication) {
            meetingCause = .camera
        } else {
            meetingCause = readMicrophone(ignoredMicrophoneApps)
        }
        return meetingCause == nil ? withoutMeeting : .meeting
    }

    /// AppKit's system presentation options can omit full screen even for a native full-screen window.
    /// Compare on-screen window bounds with display bounds, both in Core Graphics coordinates.
    private static func hasFullScreenWindow(_ pid: pid_t) -> Bool {
        // Keep the dictionaries as they are, so checking the owner doesn't bridge every key of every window.
        guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [NSDictionary]
        else { return false }
        let screens = NSScreen.screens.compactMap { screen in
            screen.displayID.map {
                (bounds: CGDisplayBounds($0), topInset: screen.safeAreaInsets.top,
                 menuBarHeight: screen.frame.maxY - screen.visibleFrame.maxY)
            }
        }
        return windows.contains { window in
            guard let frame = visibleWindowBounds(window, for: pid) else { return false }
            return screens.contains {
                fillsScreen(frame, bounds: $0.bounds, topInset: $0.topInset, menuBarHeight: $0.menuBarHeight,
                            windows: windows)
            }
        }
    }

    /// Games can put a full-screen window above the menu bar. Only exclude layers below ordinary windows.
    static func visibleWindowBounds(_ window: NSDictionary, for pid: pid_t) -> CGRect? {
        guard window[kCGWindowOwnerPID] as? pid_t == pid,
              let layer = window[kCGWindowLayer] as? Int, layer >= NSWindow.Level.normal.rawValue,
              let alpha = window[kCGWindowAlpha] as? Double, alpha > 0 else { return nil }
        return windowBounds(window)
    }

    private static func windowBounds(_ window: NSDictionary) -> CGRect? {
        guard let bounds = window[kCGWindowBounds] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }

    static func fillsScreen(_ window: CGRect, bounds: CGRect, topInset: CGFloat, menuBarHeight: CGFloat,
                            windows: [NSDictionary]) -> Bool {
        // A borderless game can cover even the menu bar without moving to its own Space.
        if window == bounds { return true }
        // A full-screen window can leave room for the menu bar or the camera housing and a one-point separator.
        let gap = window.minY - bounds.minY
        guard window.minX == bounds.minX, window.width == bounds.width, window.maxY == bounds.maxY,
              gap == menuBarHeight || (topInset > 0 && (topInset ... topInset + 1).contains(gap)) else { return false }
        // With the Dock elsewhere a zoomed window can fit just as well. In a desktop Space the desktop icons
        // have a window covering this display. A full-screen Space leaves that window behind.
        let desktop = CGWindowLevelForKey(.desktopIconWindow)
        return !windows.contains { $0[kCGWindowLayer] as? CGWindowLevel == desktop && windowBounds($0) == bounds }
    }

    /// Every open app that can be in front, with an entry for each copy that's running.
    static func openApps() -> [NamedApp] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(NamedApp.init)
    }

    private static func currentSession() -> (onConsole: Bool?, screenLocked: Bool) {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        // The lock key is only present while the screen is locked.
        return (session?[kCGSessionOnConsoleKey as String] as? Bool, session?["CGSSessionScreenIsLocked"] as? Bool ?? false)
    }

    /// Return events recheck because a missed unlock or `didstop` would otherwise pause reminders indefinitely.
    /// They only clear: a stale "locked" read could silence reminders for hours, while a stale "unlocked" read or
    /// a screen saver that keeps running only lets the countdown run behind it, so a break can pass unseen and the
    /// short/long cycle moves on.
    private func returned() {
        if !Self.currentSession().screenLocked { screenLocked = false }
        screenSaverRunning = false
    }

    /// Clears a dropped unlock or `didstop`, and a switch away from a session that someone goes on using, as they can
    /// over Screen Sharing, where no return to it follows. Call it only for input that can't arrive behind the lock
    /// screen or a screen saver, or in a session nobody is using.
    func notePersonPresent() {
        guard screenLocked || screenSaverRunning || sessionSwitches.isAway else { return }
        screenLocked = false
        screenSaverRunning = false
        sessionSwitches.notePersonPresent()
        onChange?()
    }

    /// macOS reports another app coming to the front, but not every quit: it posts no notification for an app that has
    /// given up its Dock icon by the time it quits. The app's `isTerminated` still turns true, so the app in front is
    /// observed for that, and a quit can start a break that the app held.
    private func observeAppInFront() {
        let app = appsHoldingBreaks.isEmpty ? nil : appInFront
        appInFrontObservation = app?.observe(\.isTerminated) { [weak self] _, _ in
            // KVO reports a change on the thread that made it, which needn't be the main one.
            Task { @MainActor in self?.onChange?() }
        }
    }

    /// Keeps track of the open apps that hold breaks, and ticks as one opens or quits. The workspace's list of running
    /// apps also changes for those that macOS posts no notification for: an app without an icon in the Dock, or one
    /// that has given it up by the time it quits. Nothing is observed unless breaks wait for open apps and one is
    /// chosen.
    private func observeOpenApps() {
        guard holdsBreaksWhileAppsAreOpen, !appsHoldingBreaks.isEmpty else {
            openAppsObservation = nil
            openAppsHoldingBreaks = []
            return
        }
        // Observed before they're read, so a change in between still arrives.
        openAppsObservation = openAppsObservation ?? runningApps.observe(\.runningApplications) { [weak self] _, _ in
            // KVO reports a change on the thread that made it, which needn't be the main one.
            Task { @MainActor in
                // A change from before the switch went off can arrive after it, when nothing notices the app quit.
                guard let self, self.openAppsObservation != nil else { return }
                let before = self.openAppsHoldingBreaks
                self.readOpenApps()
                // Other apps come and go without a say in the break.
                if self.openAppsHoldingBreaks != before { self.onChange?() }
            }
        }
        readOpenApps()
    }

    private func readOpenApps() {
        openAppsHoldingBreaks = runningApps.runningApplications.filter { app in
            NamedApp(app).map { appsHoldingBreaks.contains($0.id) } ?? false
        }
    }

    private func observe(
        _ name: Notification.Name,
        in center: NotificationCenter,
        update: @escaping @MainActor @Sendable (ActivityMonitor) -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                update(self)
                self.onChange?()
            }
        }
        observers.append((center, token))
    }
}

/// Which switches between login sessions are time away: only one from a session on the console, as of launch or the
/// last return to it. A session off the console can still be in use, such as over Screen Sharing, and AppKit reports
/// it resigning as bradipo launches.
struct SessionSwitches {
    private var onConsole = false
    private(set) var isAway = false

    /// A session without a reading counts as off the console: a switch away that goes uncounted only lets the
    /// countdown run, while one counted wrongly would silence reminders.
    mutating func launched(onConsole: Bool?) {
        self.onConsole = onConsole ?? false
    }

    mutating func resignedActive() {
        if onConsole { isAway = true }
        onConsole = false
    }

    mutating func becameActive() {
        onConsole = true
        isAway = false
    }

    /// Someone can go on using a session after a switch away from it, as over Screen Sharing. That's no return to the
    /// console, so another switch away still isn't from it.
    mutating func notePersonPresent() {
        isAway = false
    }
}

extension NSScreen {
    /// AppKit's own `cgDirectDisplayID` needs macOS 26.
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}

extension NamedApp {
    /// Identifies an open app. Nil for one that macOS gives no name, or neither an identifier nor a path.
    init?(_ app: NSRunningApplication) {
        guard let name = app.localizedName else { return nil }
        // Apple documents the bundle's URL as nil for a program outside a bundle, though macOS 27 gives the
        // executable's URL there. The fallback covers a nil.
        self.init(bundleIdentifier: app.bundleIdentifier, path: app.bundleURL?.path ?? app.executableURL?.path,
                  name: name)
    }
}
