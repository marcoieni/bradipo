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
    var ignoredMicrophoneApps: Set<String> = [] {
        didSet { microphone?.ignoredApps = ignoredMicrophoneApps }
    }
    /// Identifiers of the apps that hold a due break while they're in front.
    var appsHoldingBreaks: Set<String> = [] {
        // The first choice can be the app already in front. Watch for it quitting from then on.
        didSet { if appsHoldingBreaks.isEmpty != oldValue.isEmpty { observeAppInFront() } }
    }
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
    private(set) var microphone: MicrophoneMonitor?
    private var systemAsleep = false
    private var screensAsleep = CGDisplayIsAsleep(CGMainDisplayID()) != 0
    private var sessionSwitches = SessionSwitches()
    private var screenLocked = false
    /// A screen saver that is already running at launch isn't detected.
    private var screenSaverRunning = false

    init(workspace: NotificationCenter = NSWorkspace.shared.notificationCenter) {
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

    /// Time away is checked every time, since it resets the countdown, and so is an app in front that holds breaks,
    /// which comes before a meeting. Unless `readDevices` is set, the sample doesn't check whether the camera or
    /// microphone is in use, and reports no meeting.
    /// Without `includingCamera`, it leaves the camera out and doesn't set up the camera's session.
    func sample(detectMeetings: Bool, includingCamera: Bool, readDevices: Bool) -> ActivityState {
        // Setting up the camera session can take a second, which the first read would otherwise wait for.
        if detectMeetings && includingCamera { _ = cameras }
        meetingCause = nil
        let state = activityWithoutMeetings
        guard detectMeetings, readDevices, state == .active else {
            // Even starting or stopping playback on the speakers ticks the timer while we're listening. Drop the
            // listeners until a call can affect a break or the menu again.
            microphone = nil
            return state
        }
        if microphone == nil {
            microphone = MicrophoneMonitor(ignoredApps: ignoredMicrophoneApps) { [weak self] in self?.onChange?() }
        }
        // Listen before reading, so a change just after the read still ticks.
        microphone?.observe()
        // The camera check is cheap once its session is set up, so let it skip the Core Audio reads behind the
        // microphone check.
        // There's no public way to learn which app uses the camera, so ignoring an app can't cover it.
        if includingCamera && cameras.devices.contains(where: \.isInUseByAnotherApplication) {
            meetingCause = .camera
        } else if let recorder = microphone?.recorder() {
            meetingCause = .microphone(recorder.app)
        }
        return meetingCause == nil ? .active : .meeting
    }

    private var activityWithoutMeetings: ActivityState {
        if systemAsleep || screensAsleep || sessionSwitches.isAway || screenLocked || screenSaverRunning {
            return .unavailable
        }
        // An app that quit isn't in front, even before another app is activated. Some quits go unreported, and the
        // app in front is observed for them (see `observeAppInFront`).
        if !appsHoldingBreaks.isEmpty, let running = appInFront, !running.isTerminated, let app = NamedApp(running),
           appsHoldingBreaks.contains(app.id) {
            return .appInFront(app.name)
        }
        return .active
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
