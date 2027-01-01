import AppKit
import BradipoCore
import os
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private lazy var menu = makeMenu()
    private var isOpeningOrTrackingMenu = false
    private lazy var timerHeader = TimerMenuHeader(target: self, togglePause: #selector(togglePause),
                                                    snooze: #selector(snoozeBreak(_:)),
                                                    snoozeForLength: #selector(snoozeBreakForLength(_:)),
                                                    restart: #selector(restartTimer), addMinute: #selector(addMinute),
                                                    removeMinute: #selector(removeMinute))
    private lazy var breakActions = BreakActionItems(target: self, take: #selector(startBreak(_:)),
                                                     stop: #selector(endBreak))
    private lazy var takeLongBreak = NSMenuItem(title: "", action: #selector(startBreak(_:)), keyEquivalent: "")
    private lazy var settings = SettingsWindow(host: SettingsHost(
        overlay: overlay, login: login, updater: Updater(),
        ignoredApps: Binding { @MainActor [weak self] in self?.ignoredApps ?? [:] } set: { @MainActor [weak self] in
            self?.ignoredApps = $0
        },
        appsHoldingBreaks: Binding { @MainActor [weak self] in self?.appsHoldingBreaks ?? [:] } set: {
            @MainActor [weak self] in self?.appsHoldingBreaks = $0
        },
        history: history,
        apply: { [weak self] in self?.applySettings() },
        restoreDefaults: { [weak self] in self?.restoreDefaults() },
        didClose: { [weak self] in
            guard let self, !isQuitting else { return }
            returnKeyboard()
        }
    ))
    private lazy var login = LoginItem()
    private lazy var overlay = BreakOverlay(onEndBreak: { [weak self] in self?.endBreak() },
                                            onSnoozeBreak: { [weak self] in self?.snoozeBreak(for: $0) },
                                            onMoveCountdown: { [weak self] in self?.moveCountdown(by: $0) },
                                            onRestart: { [weak self] in self?.restartBreak() })
    private let notice = WarningNotice()
    private let activity = ActivityMonitor()
    private var timer: Timer?
    /// Ticks as VoiceOver starts or stops, which decides whether a countdown with the sloth in its place ticks every
    /// second.
    private var voiceOverObservation: NSKeyValueObservation?
    private var startupPeek: SlothPeek?
    /// Links that arrive before the countdown starts, which would undo what they ask for: it restarts the timer and
    /// restores the saved pause. They're read once it has started, so that a length counts from then and a moment is
    /// checked against the clock then. Nil from then on.
    private var linksBeforeCountdown: [URL]? = []
    /// Set as bradipo quits. AppKit closes every window after `applicationWillTerminate`, Settings included even when
    /// it's already hidden, and bradipo leaves the keyboard to macOS, which picks the next app as bradipo goes away.
    private var isQuitting = false
    /// Starts the scripts off the main thread, one after the other, so they start in the order of their events.
    private let scriptQueue = DispatchQueue(label: "com.marcoieni.bradipo.scripts")
    /// Drawn over the countdown's colon, or over the sloth in the countdown's place, while reminders are paused, it's
    /// outside working hours, or a call or an app holds a break that's due. It's a subview because AppKit
    /// places an `.imageOverlaps` button image without the status item's padding, so it lands left of the digits, and a
    /// wide image shifts the digits instead.
    private let stateSymbol = ClickThroughImageView()
    /// The countdown's digits behind the state symbol, dimmed, drawn where the button draws its title, which is left
    /// invisible to keep the button's width and the digits' place. They're a template image, as the sloth is, because
    /// macOS tints that to match the menu bar. A title in a dimmed color doesn't follow the menu bar:
    /// `tertiaryLabelColor` comes out dark grey on a dark one, and `labelColor` with less alpha stays bright on a
    /// display that isn't active, brighter than the running countdown there.
    private let dimmedCountdown = ClickThroughImageView()
    /// How much of the countdown or the sloth shows behind the state symbol.
    private static let dimmedOpacity: CGFloat = 0.3
    /// The sloth as the icon that takes the countdown's place in the menu bar, and dimmed as the countdown is behind
    /// the state symbol. Nil without the image, as in a build run outside its app.
    private let slothIcon = NSImage.menuBarSloth.map {
        (plain: $0.menuBarIcon(opacity: 1), dimmed: $0.menuBarIcon(opacity: AppDelegate.dimmedOpacity))
    }
    /// What the status item last showed. Nil until the first render, so that it replaces all that the launch and the
    /// startup peek put on the button. After it, only `show` sets what it holds.
    private var shownLook: StatusItemLook?

    private let defaults = UserDefaults.standard
    /// The keys of what was saved for bradipo before this launch, which say whether it ran on this Mac before (see
    /// `FirstLaunch.loginQuestion`).
    private let keysSavedBeforeLaunch: [String]
    private var deferBreaksDuringMeetings: Bool { defaults.bool(forKey: DefaultsKey.deferBreaksDuringMeetings) }
    private var cameraHoldsBreaks: Bool { defaults.bool(forKey: DefaultsKey.cameraHoldsBreaks) }
    /// Every sample follows the meeting and full-screen settings, including one for a break started by hand.
    private func sampleActivity(pollForHolds: Bool) -> ActivityState {
        activity.sample(detectMeetings: deferBreaksDuringMeetings, includingCamera: cameraHoldsBreaks,
                        detectFullScreen: defaults.bool(forKey: DefaultsKey.deferBreaksInFullScreen),
                        pollForHolds: pollForHolds)
    }
    /// Without the sloth's image the countdown always shows, as an empty status item would leave no way to the menu.
    private var menuBarCountdown: MenuBarCountdown {
        slothIcon == nil ? .always : MenuBarCountdown(saved: defaults.string(forKey: DefaultsKey.menuBarCountdown))
    }
    private var warning: BreakWarning {
        BreakWarning(lead: ScheduleLimits.seconds(defaults.integer(forKey: DefaultsKey.breakWarningSeconds),
                                                  canBeOff: true))
    }
    /// Names by identifier, so Settings can list ignored apps that aren't running.
    private var ignoredApps: [String: String] {
        get { defaults.appNames(forKey: DefaultsKey.ignoredMeetingApps) }
        set {
            defaults.set(newValue, forKey: DefaultsKey.ignoredMeetingApps)
            activity.ignoredMicrophoneApps = Set(newValue.keys)
            tick()
        }
    }
    /// Names by identifier, so Settings can list the apps that hold breaks while they aren't open.
    private var appsHoldingBreaks: [String: String] {
        get { defaults.appNames(forKey: DefaultsKey.appsHoldingBreaks) }
        set {
            defaults.set(newValue, forKey: DefaultsKey.appsHoldingBreaks)
            activity.appsHoldingBreaks = Set(newValue.keys)
            tick()
        }
    }
    /// Nil while reminders run at all hours.
    private var workingHours: WorkingHours? {
        guard defaults.bool(forKey: DefaultsKey.workingHoursOnly) else { return nil }
        return WorkingHours(rawValue: defaults.string(forKey: DefaultsKey.workingHours) ?? "")
    }
    private let calendar = Calendar.autoupdatingCurrent
    private var clock: BreakTimer {
        didSet {
            // Whatever sets or ends a timed pause, its end is saved for the next launch.
            if clock.pauseEnd != oldValue.pauseEnd { defaults.set(clock.pauseEnd, forKey: DefaultsKey.pauseEnd) }
            // Whatever starts or ends a break, its script and its shortcut run: a tick, the menu, the banner, a link
            // or time away. Every call that changes the timer comes through here on its own, which is what
            // `BreakEvent` compares.
            if let event = BreakEvent(from: oldValue, to: clock) {
                runScript(for: event)
                runShortcut(for: event)
            }
            // The history compares the timer around each call too, for a break that ends and for time away that
            // counts as the long break.
            history.record(from: oldValue, to: clock, at: Date())
        }
    }
    /// The breaks that ended, and the times away that counted as the long break, kept on this Mac while Settings has
    /// the history on.
    private let history: BreakHistoryStore
    private var now: TimeInterval { BreakTimer.now }
    /// What the timer measures time away on. Unlike `now`, it keeps counting while the Mac sleeps, such as through
    /// lunch with the lid closed, and unlike the wall clock, setting the time doesn't move it.
    private var continuousTime: TimeInterval { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000 }

    override init() {
        keysSavedBeforeLaunch = defaults.persistentDomain(forName: kCFPreferencesCurrentApplication as String)
            .map { Array($0.keys) } ?? []
        DefaultsKey.registerSettings(in: defaults)
        history = BreakHistoryStore(defaults: defaults)
        clock = BreakTimer(savedIn: defaults, now: BreakTimer.now)
        super.init()
        applyAppLists()
    }

    private func applyAppLists() {
        activity.ignoredMicrophoneApps = Set(ignoredApps.keys)
        activity.appsHoldingBreaks = Set(appsHoldingBreaks.keys)
        activity.holdsBreaksWhileAppsAreOpen = defaults.bool(forKey: DefaultsKey.holdBreaksWhileAppsAreOpen)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // bradipo shows no menu bar, but AppKit still looks up key equivalents in the main menu.
        NSApp.mainMenu = .keyEquivalents
        if let button = statusItem.button {
            button.font = .menuBarCountdown
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
            button.title = clock.formattedRemainingTime
            // The tooltip says what the accessibility label already says. Without help of its own, the button would
            // give accessibility the tooltip as its help, which VoiceOver reads after the label.
            button.setAccessibilityHelp("")
            // The mask keeps the symbol and the dimmed digits on the button as it resizes. Each starts out covering the
            // button: the button already holds the countdown's title, and a view with no frame would keep that whole
            // width as its right margin, so the button couldn't narrow for the sloth. Only the symbol's frame is set
            // again, with the countdown's text or the sloth, to put it over the colon or the sloth. The symbol is added
            // last, to be drawn over the digits.
            for view in [dimmedCountdown, stateSymbol] {
                view.frame = button.bounds
                view.autoresizingMask = [.width, .height]
                view.setAccessibilityElement(false)
                view.isHidden = true
                button.addSubview(view)
            }
            // Where the button draws its title depends on where it sits in the status item's window, not only on its
            // bounds. The window takes its height on the menu bar only as it first shows, after a launch straight
            // into a pause has already drawn the dimmed digits.
            NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: button.window,
                                                   queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if self?.dimmedCountdown.isHidden == false { self?.drawDimmedCountdown() }
                }
            }
            // A link that launches bradipo skips the peek, so that what it asks for shows at once. The peek ends by
            // making way for the countdown, which is sure to be there only if it always shows: what could put the
            // sloth there instead, such as a saved pause or working hours, isn't known until the countdown starts.
            if linksBeforeCountdown == [], menuBarCountdown == .always, let peek = SlothPeek(button: button) {
                startupPeek = peek
                let starting = String(bradipo: "Starting…")
                button.toolTip = "bradipo · \(starting)"
                button.setAccessibilityLabel("bradipo, \(starting)")
                let frames = Timer(timeInterval: 1.0 / 30, target: self, selector: #selector(animateStartup),
                                   userInfo: nil, repeats: true)
                timer = frames
                RunLoop.main.add(frames, forMode: .common)
                animateStartup()
                return
            }
        }
        startCountdown()
    }

    @objc private func animateStartup() {
        if startupPeek?.drawFrame(at: now) == false { startCountdown() }
    }

    private func startCountdown() {
        // It adds observers that mustn't be added twice.
        guard let links = linksBeforeCountdown else { return }
        linksBeforeCountdown = nil
        timer?.invalidate()
        startupPeek?.stop()
        startupPeek = nil
        // Working hours and timed pauses follow the wall clock, which can be set or change time zone while the Mac
        // stays awake. A new day can change when reminders are back from "tomorrow" to today. The observers come
        // before the clock is read below, which times the next tick, so a change just after that reading still ticks.
        for name in [Notification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange, .NSCalendarDayChanged] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
        }
        // The tick follows a restart, so it can't start a break, but it can bring up a warning that's no shorter than
        // the work interval.
        let state = sampleActivity(pollForHolds: warning.isDue(fromStartOf: clock.workDuration))
        let start = now
        let date = Date()
        clock.restart(at: start)
        // A timed pause goes on after a relaunch, such as an update's or a restart of the Mac. One that ended
        // meanwhile ends here.
        if let end = defaults.object(forKey: DefaultsKey.pauseEnd) as? Date {
            clock.setManuallyPaused(true, until: end, at: start)
            clock.resumeIfPauseEnded(by: date, at: start)
        }
        let hours = workingHours
        clock.tick(at: start, activity: state, withinWorkingHours: hours?.contains(date, in: calendar) ?? true,
                   continuousTime: continuousTime)
        activity.onChange = { [weak self] in self?.tick() }
        // VoiceOver can read the time left as soon as it starts, which with the sloth in the countdown's place could
        // otherwise be minutes old.
        voiceOverObservation = NSWorkspace.shared.observe(\.isVoiceOverEnabled) { [weak self] _, _ in
            // KVO reports a change on the thread that made it, which needn't be the main one.
            Task { @MainActor in self?.tick() }
        }
        render(at: date, workingHours: hours)
        links.forEach(run)
        // A link during the peek brings bradipo to the front, as one does later. One that launches bradipo doesn't.
        if !links.isEmpty { returnKeyboard() }
        let question = FirstLaunch.loginQuestion(
            saved: defaults.object(forKey: DefaultsKey.asksToLaunchAtLogin) as? Bool,
            usedBefore: DefaultsKey.showEarlierUse(savedKeys: keysSavedBeforeLaunch), launchedByLink: !links.isEmpty,
            launchesAtLogin: login.isRegistered, runsFromReadOnlyVolume: runsFromReadOnlyVolume)
        defaults.set(question.asksLater, forKey: DefaultsKey.asksToLaunchAtLogin)
        // From the run loop, once the launch is done. A link or a click on the sloth before then cancels it.
        if question.asksNow { perform(#selector(askToLaunchAtLogin), with: nil, afterDelay: 0, inModes: [.default]) }
    }

    /// A copy on a disk image, or one that App Translocation runs from a read-only place, is about to be replaced by
    /// one in Applications. It's the volume that tells: Applications itself isn't writable for a standard user.
    private var runsFromReadOnlyVolume: Bool {
        (try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true
    }

    /// Says where bradipo is, which on a first launch is nowhere but a sloth in the menu bar, and offers to open it at
    /// login as the switch in Settings does. A failure shows the same alert as the switch, and the switch shows what
    /// was chosen.
    @objc private func askToLaunchAtLogin() {
        DefaultsKey.stopAskingToLaunchAtLogin(in: defaults)
        let alert = NSAlert()
        // The sloth as the menu bar shows it, so the person knows which icon there to click. The title already says
        // the question is bradipo's. As a template image, it takes the alert's colors, and it's drawn again at the
        // alert's size. Without it, as in a build run outside its app, the alert shows the app icon.
        alert.icon = slothIcon?.plain
        alert.messageText = String(bradipo: "bradipo is in the menu bar")
        alert.informativeText = String(bradipo: """
            Click the sloth to pause reminders, take a break, or open Settings. Open bradipo at login to keep \
            reminders coming after you restart your Mac. You can change this in Settings.
            """)
        alert.addButton(withTitle: String(bradipo: "Open at Login"))
        // Escape answers only a button named Cancel by itself.
        alert.addButton(withTitle: String(bradipo: "Not Now")).keyEquivalent = "\u{1b}"
        NSApp.activate()
        // System Settings keeps the keyboard if it opens for the login item. Otherwise the app that was in use gets it
        // back, as after a link.
        if alert.runModal() == .alertFirstButtonReturn, login.setEnabled(true) { return }
        returnKeyboard()
    }

    /// Something the person asks for before the question shows, by a link or a click on the sloth, goes first. The
    /// question stays for the next launch, as after a launch by a link. One that has shown waits for its answer.
    private func cancelLoginQuestion() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(askToLaunchAtLogin), object: nil)
    }

    /// Runs the commands of `bradipo://` links, which other apps open, such as a hotkey in Raycast or a shortcut.
    func application(_ application: NSApplication, open urls: [URL]) {
        if linksBeforeCountdown == nil {
            cancelLoginQuestion()
            urls.forEach(run)
            returnKeyboard()
        } else {
            linksBeforeCountdown?.append(contentsOf: urls)
            // The peek ends early, as when the menu opens, so the links take effect at once.
            if startupPeek != nil { startCountdown() }
        }
    }

    /// Does what the menu item for the link's command does, and only if the menu offers it at the moment: one that
    /// the menu greys out or hides does nothing. A pause during a break, which has no pause button then, does what
    /// the menu takes for it: the snooze, then the pause. Unlike a click, a link doesn't tell the activity monitor
    /// that someone is at the Mac, as a script can open one while nobody is.
    private func run(_ url: URL) {
        let date = Date()
        let command: RemoteCommand
        do {
            command = try RemoteCommand(url, now: date, calendar: calendar)
        } catch {
            NSSound.beep()
            Logger.links.notice("""
                Ignored \(url.absoluteString, privacy: .private): \(String(describing: error), privacy: .public)
                """)
            return
        }
        // An eligible break request takes its own sample. Ticking first could start a scheduled short break
        // just as a link asks for a long one. Account for a timed pause that ended before its timer fired.
        clock.resumeIfPauseEnded(by: date, at: now)
        let requestsBreak = command == .takeBreak || command == .takeLongBreak
        if !requestsBreak || command.action(for: clock) == nil {
            // As when opening the menu, let an overdue transition finish before choosing the action.
            tick()
        }
        performMenuAction(command, fromLink: true)
    }

    /// A link has VoiceOver say what it did to a break (see `announceBreakByHand(since:)`).
    private func performMenuAction(_ command: RemoteCommand, fromLink: Bool = false) {
        switch command.action(for: clock) {
        case .pause(let end): pause(until: end, announcing: fromLink)
        case .resume: resumeReminders()
        case .takeBreak: startBreak(long: false, announcing: fromLink)
        case .takeLongBreak: startBreak(long: true, announcing: fromLink)
        case .stopBreak: stopBreak(announcing: fromLink)
        case .snoozeBreak: snoozeBreak(for: nil, announcing: fromLink)
        case .restartTimer: restartTimer()
        case .moveCountdown(let seconds): moveCountdown(by: seconds)
        case .openSettings: presentSettings()
        case nil: break
        }
    }

    /// Unless it's run with `-g`, `open` brings bradipo to the front before it hands over a link, and bradipo brings
    /// itself to the front for Settings or some of its own alerts, such as the Until… chooser or the login question.
    /// With nothing to type into, after a link or once that window closes, bradipo would only take the keyboard from
    /// the app in use, so the app that was active before gets it back. A window that takes the keyboard, such as
    /// Settings that the link opened or that's in use, keeps it.
    /// `NSApp.hide` isn't an option: it would hide a break on screen too.
    private func returnKeyboard() {
        guard NSApp.isActive, !showsKeyWindow, let app = activity.appInFront, !app.isTerminated else { return }
        NSApp.yieldActivation(to: app)
        app.activate(from: .current, options: [])
    }

    /// The break overlay's panels can't become key, so they don't count.
    private var showsKeyWindow: Bool {
        NSApp.windows.contains { $0.isVisible && $0.canBecomeKey }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if flag, showsKeyWindow { return true }
        if let button = statusItem.button { openMenu(button) }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        isQuitting = true
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        timerHeader.add(to: menu)
        let pauseDurations = timerHeader.pauseDurations
        pauseDurations.addItem(.sectionHeader(title: String(bradipo: "Pause Reminders")))
        let lengths: [(String.LocalizationValue, Int)] = [
            ("For 30 Minutes", 30), ("For 1 Hour", 60), ("For 2 Hours", 120), ("For 4 Hours", 240),
        ]
        for (title, minutes) in lengths {
            let item = pauseDurations.addItem(withTitle: String(bradipo: title), action: #selector(pauseForMinutes),
                                              keyEquivalent: "")
            item.tag = minutes
            item.target = self
        }
        pauseDurations.addItem(withTitle: String(bradipo: "Until…"), action: #selector(choosePauseEnd),
                               keyEquivalent: "").target = self
        menu.addItem(.separator())
        breakActions.add(to: menu)
        // A meeting or an app in front that keeps a break from starting by hand greys out this item as well as the
        // break action right above it, which already says what that is, so this one has nothing under its title: the
        // menu says it once.
        takeLongBreak.title = String(bradipo: "Take a Long Break Early")
        takeLongBreak.target = self
        menu.addItem(takeLongBreak)
        menu.addItem(.separator())
        menu.addItem(withTitle: String(bradipo: "Settings…"), action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: String(bradipo: "Quit bradipo"),
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        return menu
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        if menu === self.menu { timerHeader.willHighlight(item === timerHeader) }
    }

    func menuDidClose(_ menu: NSMenu) {
        if menu === self.menu { timerHeader.willHighlight(false) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        // Opening the menu checks for meetings and full screen even before a break is due, as either keeps a break
        // from starting by hand.
        tick()
    }

    /// A click can't reach the menu bar behind the lock screen or a screen saver, or in a session nobody is using, so
    /// it clears a dropped unlock or `didstop`, and a switch away from a session that's still in use.
    /// A reopen can come from `open -a` while the person is away, so it only calls `openMenu`.
    @objc private func statusItemClicked(_ button: NSStatusBarButton) {
        activity.notePersonPresent()
        openMenu(button)
    }

    private func openMenu(_ button: NSStatusBarButton) {
        if startupPeek != nil { startCountdown() }
        cancelLoginQuestion()
        guard !isOpeningOrTrackingMenu, let window = button.window else { return }
        let frame = button.convert(button.bounds, to: nil)
        let leadingX = NSApp.userInterfaceLayoutDirection == .rightToLeft ? frame.maxX : frame.minX
        var anchor = window.convertPoint(toScreen: NSPoint(x: leadingX, y: 0))
        if let event = NSApp.currentEvent, event.window === window,
           event.type == .leftMouseDown || event.type == .rightMouseDown {
            let pointer = NSEvent.mouseLocation
            // The first click on another display can arrive before AppKit moves the
            // status-item window. Use the click offset and that display's menu bar.
            if !window.frame.contains(pointer),
               let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) {
                anchor.x = pointer.x + leadingX - event.locationInWindow.x
                anchor.y = min(screen.visibleFrame.maxY, screen.frame.maxY - window.frame.height)
            }
        }
        // popUp positions the menu content. Leave room for its rounded border.
        anchor.y -= 6
        // Return the click or reopen event to macOS before entering menu tracking. While an alert or a file chooser
        // waits for an answer, such as the one for Until…, the run loop runs only the modal panel mode. Queued in the
        // default mode alone, the menu would open by itself once the window is answered, even a window that comes up
        // after the click, and until then the ticks would read the camera and microphone as for an open menu.
        isOpeningOrTrackingMenu = true
        perform(#selector(trackMenu(at:)), with: NSValue(point: anchor), afterDelay: 0,
                inModes: [.default, .modalPanel])
    }

    @objc private func trackMenu(at position: NSValue) {
        defer { isOpeningOrTrackingMenu = false }
        // Over a window that waits for an answer, an item that acts at once, such as For 30 Minutes, would act while
        // it waits. So the window comes forward instead, as `presentFromMenuBar` describes. After a click on the
        // countdown, macOS 27.2 leaves the keyboard with the app in front until the window is clicked.
        // Settings presents its restore confirmation as a sheet on the window.
        if let waiting = NSApp.modalWindow ?? NSApp.windows.first(where: { $0.isVisible && $0.attachedSheet != nil }) {
            waiting.presentFromMenuBar()
            return
        }
        guard let button = statusItem.button else { return }
        button.highlight(true)
        defer { button.highlight(false) }
        menu.popUp(positioning: nil, at: position.pointValue, in: nil)
        // The menu kept the pointer's events from the banners while it was open.
        overlay.refreshBannerCursor()
    }

    /// Reads windows, camera and microphone only if a break is due, including during the grace period, if its warning
    /// is, or if the menu is open. Other ticks need neither a list of windows nor a scan of every audio process, which
    /// an ignored app that keeps the microphone running all day can cost on each read.
    @objc private func tick() {
        // Use one timestamp, so the tick that starts a break is the one whose sample checked what could hold it.
        let time = now
        // The clock for time away is read once too, so the trial tick stays an exact copy of the tick.
        let continuousTime = self.continuousTime
        // The tick and the render read the wall clock once as well, so they agree on which side of a working-hours
        // boundary they're on. A render that read it again just after a start could schedule its wake for the end.
        let date = Date()
        // A timed pause that's over ends first, so the tick goes on as it does after resuming from the menu.
        clock.resumeIfPauseEnded(by: date, at: time)
        let hours = workingHours
        let within = hours?.contains(date, in: calendar) ?? true
        let isBreakDue = clock.isBreakDue(at: time, withinWorkingHours: within, continuousTime: continuousTime)
        let isWarningDue = warning.isDue(for: clock, at: time, withinWorkingHours: within,
                                         continuousTime: continuousTime)
        let state = sampleActivity(pollForHolds: isBreakDue || isWarningDue || isOpeningOrTrackingMenu)
        // The break that the tick starts or finishes. Once a break finishes, `breakKind` is the next one. The tick that
        // ends time away can start a new cycle, but then it never starts or finishes a break.
        let kind = clock.breakKind
        let transition = clock.tick(at: time, activity: state, withinWorkingHours: within,
                                    continuousTime: continuousTime)
        render(at: date, workingHours: hours)
        if let transition {
            announce(transition, of: kind)
            // Both sounds are off until turned on in Settings. They mark only the changes `BreakTimer.tick` reports,
            // so starting or stopping a break from the menu or banner, or time away ending one, plays nothing.
            let sound: BreakSound = switch transition {
            case .started: .start
            case .finished: .end
            }
            if defaults.bool(forKey: sound.isOnKey) {
                BreakSound.play(sound.fileName(saved: defaults.string(forKey: sound.fileNameKey)))
            }
        }
    }

    /// `date` is the moment the tick before it read the clock, which it reads after `now`, the clock the countdown
    /// runs on. The next tick is timed from `date`, and timed from an earlier moment, it could come just before what
    /// it's for and find nothing changed.
    private func render(at date: Date, workingHours: WorkingHours?) {
        let resting = clock.phase == .resting
        // The text needs the next boundary only outside working hours. The timer needs it only when it can wake
        // for it. Share the search when both need it.
        lazy var boundary = workingHours?.nextBoundary(after: date, in: calendar)
        let text = StatusText(for: clock, meetingCause: activity.meetingCause,
                              nextWorkingHoursBoundary: boundary, at: date, in: calendar)
        let symbol: StatusItemLook.Symbol? = switch clock.pauseReason {
        case .manual: .init(name: "pause.fill", size: NSFont.systemFontSize)
        // At the text's size the moon would be wider than the pause symbol and cover the digits beside the colon.
        case .outsideWorkingHours: .init(name: "moon.fill", size: 9)
        // A break that a call or an app holds would otherwise look like any other moment, and with the sloth
        // there isn't even a 0:00: an app that keeps the microphone on, such as dictation, could hold breaks for hours
        // unseen. Its sand is all in the bottom half, as the time is up. At the text's size the hourglass would be no
        // wider than the pause symbol, but most of a point taller.
        case .meeting, .appInFront, .appOpen: .init(name: "hourglass.bottomhalf.filled", size: 12)
        case .unavailable, nil: nil
        }
        // `menuBarCountdown` already always shows the countdown without the sloth. Checking here too keeps the button
        // from going blank if that changes.
        let countdown = menuBarCountdown.isShown(for: clock) || slothIcon == nil ? clock.formattedRemainingTime : nil
        show(StatusItemLook(face: .init(countdown: countdown, symbol: symbol), toolTip: text.toolTip,
                            accessibilityLabel: text.accessibilityLabel))
        // Opening the menu ticks before it shows, so a closed menu needs neither its views nor their updates.
        if isOpeningOrTrackingMenu {
            timerHeader.update(timer: clock, text: text, dimmed: symbol != nil)
            breakActions.update(timer: clock, text: text)
            // While the long break is next, the break action already offers it.
            takeLongBreak.isHidden = resting || !clock.longBreaksEnabled || clock.breakKind == .long
            takeLongBreak.isEnabled = clock.canStartBreak
        }
        // VoiceOver reads the time left as the notice comes up, rather than each second of it. It's read before what a
        // tick or an action announces after its render, such as the end of a break, which then cuts it off.
        let warning = self.warning
        if !warning.isShown(for: clock) {
            notice.hide()
        } else if notice.show(warning, for: clock) {
            NSApp.announce(text.menuAccessibilityLabel)
        }
        if resting {
            overlay.show(timer: clock)
        } else {
            overlay.hide()
        }

        timer?.invalidate()
        // Opening the menu ticks, and so does VoiceOver starting, so the time left they read is right at once, and
        // then every second. Outside working hours, the open menu ticks every second too, so its break actions follow
        // a call that starts or ends. After the menu closes, its last tick, at most a second later, goes back to the
        // usual wakes. A sleeping Mac holds the timer back, and waking ticks, which ends a pause that's over.
        guard let delay = clock.timeUntilNextTick(
            menuBarCountdown: menuBarCountdown, menuIsOpen: isOpeningOrTrackingMenu,
            voiceOverIsRunning: NSWorkspace.shared.isVoiceOverEnabled,
            showsBreakBanner: defaults.bool(forKey: DefaultsKey.showBreakBanner), warning: warning, at: date,
            nextWorkingHoursBoundary: boundary
        ) else {
            timer = nil
            return
        }
        // The delay counts from the tick's reading of the clock, so the time it took to sample and render doesn't make
        // a deadline late, such as a pause's end, a working-hours boundary or a break coming due.
        let next = Timer(fireAt: date.addingTimeInterval(delay), interval: 0, target: self, selector: #selector(tick),
                         userInfo: nil, repeats: false)
        // Give macOS some room to coalesce wake-ups, but not the 10% of the interval that Apple suggests for a
        // repeating timer: with the sloth in the countdown's place, a wake can be 20 minutes away, for a break that
        // must still start on time. Ticks often fire the full 0.1 s late: the countdown reschedules from the remaining
        // time, so its lag doesn't build up, but a break that a meeting holds rechecks every 1 to 1.1 s.
        next.tolerance = 0.1
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    /// Puts `look` on the status item, leaving alone what's already there. Setting a title or an image to the one the
    /// button has costs as much as a change, a few milliseconds, and a render can come every second with nothing new
    /// to draw, such as while a call holds a break, or while the sloth stands in for a countdown whose seconds only the
    /// accessibility label reads.
    private func show(_ look: StatusItemLook) {
        guard let button = statusItem.button else { return }
        let shown = shownLook
        shownLook = look
        let face = look.face
        if face != shown?.face {
            // The window resizes as the title or the image changes, and would have the digits drawn again from a title
            // on its way out. Where they show, they're drawn once the title is in place.
            dimmedCountdown.isHidden = true
            if let time = face.countdown {
                button.image = nil
                button.imagePosition = .noImage
                button.title = time
                if face.symbol != nil {
                    button.attributedTitle = button.attributedTitle.withForegroundColor(.clear)
                    drawDimmedCountdown()
                }
                // The title is monospaced, so in m:ss the colon sits half a character left of center.
                let halfCharacter = button.attributedTitle.size().width / CGFloat(time.count) / 2
                stateSymbol.frame = button.bounds.offsetBy(dx: time.count == 4 ? -halfCharacter : 0, dy: 0)
            } else {
                button.title = ""
                button.image = face.symbol == nil ? slothIcon?.plain : slothIcon?.dimmed
                button.imagePosition = .imageOnly
                stateSymbol.frame = button.bounds
            }
            stateSymbol.symbolConfiguration = face.symbol.map { .init(pointSize: $0.size, weight: .bold) }
            stateSymbol.image = face.symbol.flatMap {
                NSImage(systemSymbolName: $0.name, accessibilityDescription: nil)
            }
            stateSymbol.isHidden = face.symbol == nil
            dimmedCountdown.isHidden = face.countdown == nil || face.symbol == nil
        }
        if look.toolTip != shown?.toolTip { button.toolTip = look.toolTip }
        if look.accessibilityLabel != shown?.accessibilityLabel {
            button.setAccessibilityLabel(look.accessibilityLabel)
        }
    }

    /// Draws the button's title, which is invisible, into the dimmed digits, in the rect where the button draws it.
    /// The digits' view covers the button, so it sits on whole points, as the button does, and the digits are drawn
    /// the way the title is, even where its rect is half a point off. A view placed at that rect would be left for a
    /// 1× display to resample.
    private func drawDimmedCountdown() {
        guard let button = statusItem.button else { return }
        // The digits are black because only the alpha of a template image counts. The colon would show through the
        // symbol, such as between the pause symbol's bars. The digits follow the menu bar's appearance as it changes,
        // without being drawn again.
        let digits = button.attributedTitle.withForegroundColor(.black.withAlphaComponent(Self.dimmedOpacity))
        digits.addAttribute(.foregroundColor, value: NSColor.clear, range: (button.title as NSString).range(of: ":"))
        let titleRect = button.cell?.titleRect(forBounds: button.bounds) ?? button.bounds
        dimmedCountdown.image = .template(of: digits, in: titleRect, size: button.bounds.size)
    }

    /// The banner never takes VoiceOver's focus and the sounds are off by default, so this is how VoiceOver tells
    /// someone that a break has begun or run its full length. It follows the render, which picks the phrase of a break
    /// that begins. It marks the changes `BreakTimer.tick` reports, as the sounds do, and a break that a link starts or
    /// stops (see `announceBreakByHand(since:)`, which says a link's snooze itself). A break started from the menu
    /// isn't announced as it begins: VoiceOver has just read the item that started it. One stopped or snoozed from the
    /// menu or the banner, or ended by time away, isn't announced as it ends.
    private func announce(_ transition: BreakTransition, of kind: BreakKind) {
        let title = kind.title()
        let text = switch transition {
        case .started: overlay.bannerPhrase.flatMap { $0 == title ? nil : String(bradipo: "\(title). \($0)") } ?? title
        case .finished: kind == .short ? String(bradipo: "Short break over") : String(bradipo: "Long break over")
        }
        NSApp.announce(text)
    }

    /// A link can come from a hotkey in Raycast or Shortcuts, with no menu item for VoiceOver to read, and the banner
    /// doesn't take VoiceOver's focus, so VoiceOver says what the link did to a break, as for a tick: that a break it
    /// started began, or that one it stopped or snoozed is over or snoozed. A pause during a break snoozes the break,
    /// so it says the break is snoozed, and, as for a pause at any other time, nothing of the pause, which the menu
    /// and the countdown's tooltip show. `old` is the timer right before the link's call. A link turned down says
    /// nothing, and the tick announces what it did on the way itself, such as a break that came due as a link resumed
    /// reminders.
    private func announceBreakByHand(since old: BreakTimer) {
        switch BreakByHand(from: old, to: clock) {
        case .started(let kind)?: announce(.started, of: kind)
        case .stopped(let kind)?: announce(.finished, of: kind)
        case .snoozed(let kind)?:
            NSApp.announce(
                kind == .short ? String(bradipo: "Short break snoozed") : String(bradipo: "Long break snoozed"))
        case nil: break
        }
    }

    /// Runs the file chosen in Settings for a break that starts or ends, if there's one, and doesn't wait for it.
    /// Unlike the sounds and the announcement, it marks every start and end. Quitting bradipo during a break ends
    /// nothing, so the end script doesn't run then.
    private func runScript(for event: BreakEvent) {
        guard let path = defaults.string(forKey: event.keys.script), !path.isEmpty else { return }
        scriptQueue.async {
            do {
                try BreakScript.run(atPath: path, for: event) { failure in
                    guard let failure else { return }
                    Logger.scripts.error("""
                        \(path, privacy: .private) failed: \(failure.localizedDescription, privacy: .public)
                        """)
                }
            } catch {
                Logger.scripts.error("""
                    Couldn't run \(path, privacy: .private): \(error.localizedDescription, privacy: .public)
                    """)
            }
        }
    }

    /// Runs the shortcut chosen in Settings for a break that starts or ends, if there's one, and doesn't wait for it.
    /// It marks the same starts and ends as the script. Unlike a script, it starts right here on the main thread, which
    /// keeps the shortcuts in the order of their events: the `shortcuts` command comes with macOS, so no slow disk
    /// holds up its start, and its input is already in its pipe.
    private func runShortcut(for event: BreakEvent) {
        guard let identifier = defaults.string(forKey: event.keys.shortcut), !identifier.isEmpty else { return }
        // As in Settings, a shortcut saved without its name goes by its identifier.
        let saved = defaults.string(forKey: event.keys.shortcutName) ?? ""
        let name = saved.isEmpty ? identifier : saved
        do {
            try BreakShortcut.run(identifier: identifier, for: event) { failure in
                guard let failure else { return }
                Logger.shortcuts.error("""
                    \(name, privacy: .private) failed: \(failure.localizedDescription, privacy: .public)
                    """)
            }
        } catch {
            Logger.shortcuts.error("""
                Couldn't run \(name, privacy: .private): \(error.localizedDescription, privacy: .public)
                """)
        }
    }

    @objc private func startBreak(_ sender: NSMenuItem) {
        startBreak(long: sender === takeLongBreak)
    }

    /// Starts the next break, or a long one if `long` is set, unless the timer turns it down after a fresh look at the
    /// Mac, such as during a meeting or while reminders are paused. A long break needs long breaks to be on.
    private func startBreak(long: Bool, announcing: Bool = false) {
        // The break's own tick finishes it on schedule, and rendering here would reschedule that tick from stale time.
        guard clock.phase == .working else { return }
        let time = now
        let date = Date()
        let hours = workingHours
        let old = clock
        clock.startBreak(long ? .long : nil, at: time,
                         activity: sampleActivity(pollForHolds: true),
                         withinWorkingHours: hours?.contains(date, in: calendar) ?? true, continuousTime: continuousTime)
        render(at: date, workingHours: hours)
        // After the render, which picks the break's phrase.
        if announcing { announceBreakByHand(since: old) }
    }

    /// The timer turns a restart down for a break that has run out, which the tick then finishes as usual.
    @objc private func restartTimer() {
        let phase = clock.phase
        clock.restart(at: now)
        tick()
        // The tick announces the end of a break whose restart was turned down. A countdown that's still held after the
        // restart, such as outside working hours, isn't running, so, as in `StatusText`, its time isn't read.
        guard clock.phase == phase, clock.pauseReason == nil else { return }
        // As for − and + beside it, the button, its shortcut or a link says nothing of what it did, so VoiceOver reads
        // the new time.
        NSApp.announce(clock.spokenRemainingTime())
    }

    /// VoiceOver can press the restart button of a banner that's gone, which mustn't restart work or end a pause.
    private func restartBreak() {
        guard clock.phase == .resting else { return }
        restartTimer()
    }

    @objc private func addMinute() {
        moveCountdown(by: BreakTimer.countdownStep)
    }

    @objc private func removeMinute() {
        moveCountdown(by: -BreakTimer.countdownStep)
    }

    /// Adds `seconds` to the countdown, or takes them from it if they're negative, as the − and + buttons in the menu
    /// and on the banner, or a link, ask. The timer turns down a move that it no longer offers, such as taking a minute
    /// once less than one is left, or lengthening a break that has run out, which the tick then finishes as usual.
    private func moveCountdown(by seconds: TimeInterval) {
        let phase = clock.phase
        let moved = clock.moveCountdown(by: seconds, at: now)
        tick()
        // A move can leave a break a fraction of a second, which the tick then ends. VoiceOver announces that instead.
        guard moved, clock.phase == phase else { return }
        // A button or a link says nothing of what it did, so VoiceOver reads the new time. Each move's time cuts off
        // the last one's, rather than queueing behind it.
        NSApp.announce(clock.spokenRemainingTime())
    }

    /// The timer turns a stop down for a break that has run out, which the tick then finishes as usual.
    @objc private func endBreak() {
        stopBreak(announcing: false)
    }

    private func stopBreak(announcing: Bool) {
        let old = clock
        clock.endBreak(at: now)
        // Before the tick, so that VoiceOver says it before anything the tick announces.
        if announcing { announceBreakByHand(since: old) }
        tick()
    }

    /// Sent during a break by the snooze button beside the countdown and by its shortcut, ⌘P.
    @objc private func snoozeBreak(_ sender: Any?) {
        snoozeBreak(for: nil)
    }

    /// Snoozes the break for the length that the chosen item holds as its tag, in seconds. The list stays open as the
    /// break ends or working hours do (see `TimerMenuHeader`). A length that the break can no longer be snoozed for
    /// then is turned down with a beep, as a pause's end that has gone by is, rather than doing nothing or having the
    /// break wait for working hours.
    @objc private func snoozeBreakForLength(_ sender: NSMenuItem) {
        let length = TimeInterval(sender.tag)
        // `snoozeChoices` lists lengths between breaks too.
        guard clock.canSnooze, clock.snoozeChoices.contains(length) else {
            NSSound.beep()
            return
        }
        snoozeBreak(for: length)
    }

    /// Snoozes the break for `length`, as the banner's or the menu's list of lengths asks, or for the snooze length
    /// set. The timer turns a snooze down for a break that has run out, which the tick then finishes as usual.
    private func snoozeBreak(for length: TimeInterval?, announcing: Bool = false) {
        let old = clock
        clock.snoozeBreak(for: length, at: now)
        // Before the tick, as for a stop.
        if announcing { announceBreakByHand(since: old) }
        tick()
    }

    /// Ask for the keyboard during the menu action, while macOS is handling the user's selection. Plain
    /// `activate()` can leave it with the previous app on a keyboard selection. Defer the window until
    /// the menu highlight clears.
    private func presentAfterMenuCloses(_ action: Selector) {
        NSApp.activate(ignoringOtherApps: true)
        perform(action, with: nil, afterDelay: 0, inModes: [.default])
    }

    @objc private func showSettings() {
        presentAfterMenuCloses(#selector(presentSettings))
    }

    @objc private func presentSettings() {
        settings.presentFromMenuBar()
    }

    @objc private func resumeReminders() {
        clock.setManuallyPaused(false, at: now)
        tick()
    }

    @objc private func togglePause() {
        performMenuAction(.togglePause(until: nil))
    }

    @objc private func pauseForMinutes(_ sender: NSMenuItem) {
        pause(until: BreakTimer.endOfPause(lasting: sender.tag, from: Date(), in: calendar))
    }

    /// Pauses until `end` on the wall clock, or until resumed if it's nil. During a break, which a link can pause in,
    /// or which can start while the list of pause lengths or the chooser is open, the timer snoozes the break first,
    /// and the end script and shortcut run as for any snooze.
    private func pause(until end: Date?, announcing: Bool = false) {
        // The moment can go by while the chooser is open, or while a link waits for its tick. Pausing until then
        // would end at once, and take a pause that's already running with it.
        if let end, !(Date() < end) {
            NSSound.beep()
            return
        }
        let old = clock
        clock.pause(until: end, at: now)
        // Before any tick, as for a snooze.
        if announcing { announceBreakByHand(since: old) }
        // The timer turns down a snooze, and so the pause, during a break that has run out. The tick finishes that
        // break as usual, and the pause starts after it.
        if clock.phase == .resting {
            tick()
            clock.pause(until: end, at: now)
            // It also turns them down during a strict break, which goes on. That one can start while the list of pause
            // lengths or the chooser is open.
            if clock.phase == .resting { NSSound.beep() }
        }
        tick()
    }

    @objc private func choosePauseEnd() {
        presentAfterMenuCloses(#selector(askForPauseEnd))
    }

    @objc private func askForPauseEnd() {
        let date = Date()
        let prompt = String(bradipo: "Pause reminders until")
        let picker = StepperlessDatePicker()
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = [.yearMonthDay, .hourMinute]
        // In the person's own locale, as the time pickers in Settings, so that it has the clock that the menu then
        // says the pause ends by. AppKit's picker would take `Locale.current`, which can have another (see
        // `Locale.own`).
        picker.locale = .own
        // It starts at the end of a timed pause that's running, or else at the next full hour, and the next minute is
        // the first that's still to come.
        let start = clock.suggestedPauseEnd(at: date, in: calendar)
        picker.minDate = calendar.dateInterval(of: .minute, for: date)?.end
        picker.dateValue = start
        picker.sizeToFit()
        picker.setAccessibilityLabel(prompt)
        let alert = NSAlert()
        alert.messageText = prompt
        alert.accessoryView = picker
        alert.addButton(withTitle: String(bradipo: "Pause"))
        alert.addButton(withTitle: String(bradipo: "Cancel"))
        alert.window.initialFirstResponder = picker
        // The alert centers a view that's narrower than it is, under text that starts at the leading edge.
        // As wide as the row of buttons, the picker lines up with them.
        alert.layout()
        if let buttons = alert.buttons.first?.superview {
            picker.frame.size.width = buttons.frame.width
            alert.layout()
        }
        // The chooser is hidden by the time `runModal()` returns, whichever button closed it.
        defer { returnKeyboard() }
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        pause(until: BreakTimer.pauseEnd(chosen: picker.dateValue, suggested: start, in: calendar))
    }

    private func restoreDefaults() {
        DefaultsKey.restoreSettings(in: defaults, undoManager: settings.undoManager)
        overlay.resetBanners()
        applySettings()
        login.setEnabled(false)
    }

    /// Settings saves a change before asking for it to be applied.
    private func applySettings() {
        overlay.applySettings()
        applyAppLists()
        clock.configure(savedIn: defaults, at: now)
        tick()
    }
}

private extension UserDefaults {
    func duration(forKey key: String, canBeOff: Bool = false) -> TimeInterval {
        TimeInterval(ScheduleLimits.seconds(integer(forKey: key), canBeOff: canBeOff))
    }

    var shortBreaks: Int {
        ScheduleLimits.shortBreaks(integer(forKey: DefaultsKey.shortBreaksBeforeLongBreak))
    }
}

extension BreakTimer {
    /// A timer with the lengths and the cycle saved in Settings, for the app's own timer and for a preview of a break.
    init(savedIn defaults: UserDefaults, now: TimeInterval) {
        // A timer can't be made without these two. Configuring it with the same two leaves its countdown alone, and
        // applies every setting the way a change in Settings does, so a setting added there applies from launch too.
        self.init(workDuration: defaults.duration(forKey: DefaultsKey.workSeconds),
                  breakDuration: defaults.duration(forKey: DefaultsKey.breakSeconds), now: now)
        configure(savedIn: defaults, at: now)
    }

    /// Applies the lengths, the cycle and whether breaks are strict, as saved in Settings.
    mutating func configure(savedIn defaults: UserDefaults, at now: TimeInterval) {
        strictBreaks = defaults.bool(forKey: DefaultsKey.strictBreaks)
        configure(workDuration: defaults.duration(forKey: DefaultsKey.workSeconds),
                  breakDuration: defaults.duration(forKey: DefaultsKey.breakSeconds),
                  longBreakDuration: defaults.duration(forKey: DefaultsKey.longBreakSeconds),
                  shortBreaksBeforeLongBreak: defaults.shortBreaks,
                  longBreaksEnabled: defaults.bool(forKey: DefaultsKey.longBreaksEnabled),
                  snoozeDuration: defaults.duration(forKey: DefaultsKey.snoozeSeconds),
                  // Settings greys out the grace period after a meeting while breaks aren't deferred during meetings,
                  // so it applies to no break then, not even one that a call held as deferring was turned off.
                  meetingGracePeriod: defaults.bool(forKey: DefaultsKey.deferBreaksDuringMeetings)
                      ? defaults.duration(forKey: DefaultsKey.meetingGracePeriodSeconds, canBeOff: true) : 0,
                  appGracePeriod: defaults.duration(forKey: DefaultsKey.appGracePeriodSeconds, canBeOff: true), at: now)
    }
}

extension BreakTimer {
    /// The moment it is on the clock the app ticks its timer by: the Mac's uptime, which stands still while the Mac
    /// sleeps and can't be set, unlike the clock on the wall. The banner reads it too, for how far its break has run
    /// since the last tick.
    static var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
}

extension BreakKind {
    /// Where Settings saves the phrases the banner shows for this kind of break.
    var phrasesKey: String { self == .short ? DefaultsKey.shortBreakPhrases : DefaultsKey.longBreakPhrases }
}

private extension BreakEvent {
    /// Where Settings saves what runs for this event: the path of the file that runs, the identifier of the shortcut
    /// that runs, and the name of that shortcut.
    var keys: (script: String, shortcut: String, shortcutName: String) {
        switch self {
        case .started:
            (DefaultsKey.breakStartScript, DefaultsKey.breakStartShortcut, DefaultsKey.breakStartShortcutName)
        case .ended:
            (DefaultsKey.breakEndScript, DefaultsKey.breakEndShortcut, DefaultsKey.breakEndShortcutName)
        }
    }
}

extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.marcoieni.bradipo"

    /// A link can come from a web page, which could open it again and again, so one that's turned away is noted here
    /// rather than in an alert.
    static let links = Logger(subsystem: subsystem, category: "links")

    /// A break can start or end while nobody is at the Mac to read an alert, so a script that can't be run, or that
    /// fails as it runs, is noted here, without a beep. Its row in Settings says when its file is missing or isn't
    /// executable.
    static let scripts = Logger(subsystem: subsystem, category: "scripts")

    /// A shortcut that fails to run is noted here, for the same reason as a script, and its row in Settings says when
    /// it has been deleted. A list of the shortcuts that fails shows nowhere in Settings, so it's noted here too.
    static let shortcuts = Logger(subsystem: subsystem, category: "shortcuts")
}

extension NSApplication {
    /// Has VoiceOver say `text` at once, cutting off what it was saying rather than queueing behind it.
    func announce(_ text: String) {
        NSAccessibility.post(element: self, notification: .announcementRequested, userInfo: [
            .announcement: text,
            .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}

extension NSAttributedString {
    func withForegroundColor(_ color: NSColor) -> NSMutableAttributedString {
        let text = NSMutableAttributedString(attributedString: self)
        text.addAttribute(.foregroundColor, value: color, range: NSRange(location: 0, length: text.length))
        return text
    }
}

private extension NSImage {
    /// `text` drawn in a template image of `size`, from the top of `rect`, as a button draws its title in its title
    /// rect. The image is flipped, as a button is, so `rect` can be a rect on the button.
    static func template(of text: NSAttributedString, in rect: NSRect, size: NSSize) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            text.draw(in: rect)
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// What the status item shows, which a render compares with what it last showed, part by part.
private struct StatusItemLook {
    var face: Face
    var toolTip: String
    /// It reads the seconds left, so it can change every second while the face stays the same.
    var accessibilityLabel: String

    /// What's drawn on the status item.
    struct Face: Equatable {
        /// The time left, or nil while the sloth stands in for it. The sloth is dimmed behind a symbol.
        var countdown: String?
        /// Drawn over the countdown's colon, or over the sloth.
        var symbol: Symbol?
    }

    struct Symbol: Equatable {
        var name: String
        var size: CGFloat
    }
}

private final class ClickThroughImageView: NSImageView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// The menu's break action: the item that takes the next break, or during a break the one that stops it, in its place.
///
/// They're two items, each with its own action for good, rather than one that changes its action. AppKit sends a chosen
/// item's action only once the menu has faded out, about half a second later, and it sends the action the item has by
/// then. The open menu renders every second, so a break that started or ended in between would have one item send the
/// opposite of what was chosen: Stop Short Break chosen as the break ran out would start the next break, and Take a
/// Short Break chosen as one came due would stop it. Sent once its moment has gone by, each action does nothing: a
/// break can't start during one, and between breaks there's none to stop.
///
/// Only one of them is in the menu at a time: as a break starts or ends, the other takes its place. Hidden instead, an
/// item highlighted with the keyboard stays chosen in an open menu, so with Stop Short Break highlighted as its break
/// ended, Return pressed just before the next break started would stop that break. Taken out of the menu, the item
/// loses the keyboard's highlight, and Return closes the menu without sending anything.
@MainActor
struct BreakActionItems {
    /// "Take a Short Break" or "Take a Long Break", whichever is next. It's in the menu between breaks.
    let take: NSMenuItem
    /// "Stop Short Break" or "Stop Long Break". It's in the menu during a break.
    let stop: NSMenuItem

    init(target: AnyObject, take takeAction: Selector, stop stopAction: Selector) {
        take = NSMenuItem(title: "", action: takeAction, keyEquivalent: "")
        stop = NSMenuItem(title: "", action: stopAction, keyEquivalent: "")
        take.target = target
        stop.target = target
    }

    /// Adds the item that takes a break. `update` puts the one that stops it in its place during a break.
    func add(to menu: NSMenu) {
        menu.addItem(take)
    }

    /// Puts the item for the phase of `timer` in the break action's place, with the break action's title and subtitle
    /// in `text`. The other item keeps the text it last showed.
    func update(timer: BreakTimer, text: StatusText) {
        let resting = timer.phase == .resting
        let shown = resting ? stop : take
        let replaced = resting ? take : stop
        // The text goes on before the item goes in. In an open menu, AppKit keeps an item's height when its subtitle
        // comes or goes, which would clip the item or leave a gap under it.
        shown.setTitle(text.breakActionTitle, subtitle: text.breakActionSubtitle)
        take.isEnabled = timer.canStartBreak
        stop.isEnabled = timer.canStopBreak
        if let menu = replaced.menu {
            let index = menu.index(of: replaced)
            menu.removeItem(at: index)
            menu.insertItem(shown, at: index)
        }
    }
}

private extension NSMenuItem {
    /// Sets the title, and the subtitle below it unless that's nil.
    ///
    /// AppKit draws a title and its subtitle as one text aligned by the Mac's language, which `RightToLeftApplication`
    /// doesn't change, so in a right-to-left language on a left-to-right Mac both lines would sit on the left of the
    /// menu. There the item gets both lines as one right-aligned attributed title, the second in AppKit's subtitle font
    /// and color. Its subtitle stays nil: AppKit wouldn't draw it beside an attributed title, but would still make room
    /// for it.
    @MainActor func setTitle(_ title: String, subtitle: String?) {
        guard let subtitle, NSApp.userInterfaceLayoutDirection == .rightToLeft,
              NSParagraphStyle.defaultWritingDirection(forLanguage: nil) == .leftToRight else {
            attributedTitle = nil
            self.title = title
            self.subtitle = subtitle
            return
        }
        let style = NSMutableParagraphStyle()
        style.alignment = .right
        let text = NSMutableAttributedString(string: title + "\n", attributes: [.paragraphStyle: style])
        text.append(NSAttributedString(string: subtitle, attributes: [
            .paragraphStyle: style, .font: NSFont.preferredFont(forTextStyle: .subheadline),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]))
        attributedTitle = text
        self.subtitle = nil
    }
}

private extension NSMenu {
    /// Keyboard shortcuts for windows and their text fields. bradipo shows no menu bar of its own, but VoiceOver and
    /// Voice Control would still list these items, with their titles in English, so they're hidden. Their shortcuts
    /// work all the same.
    static var keyEquivalents: NSMenu {
        let items = NSMenu()
        for (title, action, key) in [
            ("Close", #selector(NSWindow.performClose(_:)), "w"),
            (String(bradipo: "Search"), #selector(SettingsWindow.searchSettings(_:)), "f"),
            (String(bradipo: "Quit bradipo"), #selector(SettingsWindow.quit(_:)), "q"),
            ("Undo", Selector(("undo:")), "z"),
            ("Redo", Selector(("redo:")), "Z"),
            ("Cut", #selector(NSText.cut(_:)), "x"),
            ("Copy", #selector(NSText.copy(_:)), "c"),
            ("Paste", #selector(NSText.paste(_:)), "v"),
            ("Select All", #selector(NSText.selectAll(_:)), "a"),
        ] {
            let item = items.addItem(withTitle: title, action: action, keyEquivalent: key)
            item.isHidden = true
            item.allowsKeyEquivalentWhenHidden = true
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = items
        return menu
    }
}

extension NSMenu {
    /// Adds an item under a heading for each length that the arrows beside the snooze buttons, in the menu and on the
    /// banner, offer to snooze the break of `timer` for: all but the snooze buttons' own, as `otherSnoozeLengths` lists
    /// them. Each item holds its length in seconds as its tag. None is checked: a length chosen here is for that
    /// snooze alone and leaves the one set as it is, while a check would read as a choice that moves to the item
    /// picked.
    func addSnoozeLengths(of timer: BreakTimer, action: Selector, target: AnyObject) {
        addItem(.sectionHeader(title: String(bradipo: "Snooze for")))
        for length in timer.otherSnoozeLengths {
            let item = addItem(withTitle: DurationDraft.title(Int(length)), action: action, keyEquivalent: "")
            item.target = target
            item.tag = Int(length)
        }
    }
}

extension NSWindow {
    /// Brings the window to the front on the active Space, and asks to activate.
    /// Call on a window that doesn't hide on deactivation: macOS can turn down the
    /// menu-bar app's request to activate, so the window is ordered front anyway,
    /// and moves to the active Space, since macOS doesn't switch Spaces for an app
    /// it doesn't activate. The Settings… menu item asks to activate as its action
    /// starts, before this runs, as `presentAfterMenuCloses` explains.
    @MainActor func presentFromMenuBar() {
        collectionBehavior.insert(.moveToActiveSpace)
        makeKeyAndOrderFront(nil)
        NSApp.activate()
        orderFrontRegardless()
    }
}
