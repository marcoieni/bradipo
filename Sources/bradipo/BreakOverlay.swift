import AppKit
import BradipoCore
import Carbon.HIToolbox
import ColorSync
import Observation
import SwiftUI

@MainActor
final class BreakOverlay: NSObject {
    private var glows: [ReminderPanel] = []
    private var banners: [ReminderPanel] = []
    /// What hides the apps on every display during a break, or a preview of one, while Settings has breaks cover the
    /// screen. The glow is drawn on them then, rather than on panels of its own.
    private var covers: [ReminderPanel] = []
    /// bradipo's own windows brought above the covers, such as Settings chosen from the menu.
    private var raisedWindows = RaisedWindows()
    /// As a banner that has the keyboard goes, AppKit gives the keyboard to another window of bradipo's, such as
    /// Settings under the cover, which nobody asked to see.
    private var isDismissingBanners = false
    /// When a banner over a cover can take the keyboard, on the clock of `BreakTimer.now`: once the break has faded
    /// in, so that an Esc or a key meant for an app as the break comes up still goes there. It's as long with Reduce
    /// Motion, which shows the break at once.
    private var keyboardDue: TimeInterval = 0
    private static let fadeDuration: TimeInterval = 0.55
    /// A drag of the glow's slider in Settings holds its preview until the drag ends.
    private var isHoldingGlowPreview = false
    /// Hides the glow a second after `previewGlowBriefly()` was last called. After a change made with the mouse button
    /// down, it then also waits while the button is down. Nil while none is pending.
    private var glowPreviewEnd: Task<Void, Never>?
    /// The glow shows without a break, or a preview of one, while a drag of its slider holds it or a brief preview of
    /// it is pending.
    private var isPreviewingGlow: Bool { isHoldingGlowPreview || glowPreviewEnd != nil }
    /// Where the overlay reads and saves its settings and the banners' placements: the app's own, except in the tests.
    /// The banner and the glow read the accent color from the app's own settings even then.
    private let defaults: UserDefaults
    private var coversScreen: Bool { defaults.bool(forKey: DefaultsKey.coverScreen) }
    /// A cover always has the banner on it, whatever the banner's own switch says: without it, there would be no
    /// phrase, no time left, and no button to stop the break.
    var showsBanner: Bool { coversScreen || defaults.bool(forKey: DefaultsKey.showBreakBanner) }
    /// Off until turned on, so people watching a screen share or recording don't see the glow, the banner or the cover.
    private var sharingType: NSWindow.SharingType {
        defaults.bool(forKey: DefaultsKey.showBreaksInScreenSharing) ? .readOnly : .none
    }
    let intensity: BorderGlowIntensity
    /// Whether a break or a preview of one is on screen, which the row in Settings that previews a break follows.
    let breakScreen = BreakScreen()
    /// The break on screen, or the preview of one. It's set only as one starts or ends: a tick changes its timer.
    private var countdown: BreakCountdown? {
        didSet {
            breakScreen.showing = countdown.map { $0.isPreview ? .preview : .break }
            // A break that takes over from a preview finds the cover already up.
            if covers.isEmpty { keyboardDue = BreakTimer.now + Self.fadeDuration }
        }
    }
    /// The next tick of a preview, which runs on a timer of its own: the app ticks only its own timer, and with the
    /// sloth in the countdown's place, its ticks can be 20 minutes apart. Nil while there's no preview.
    private var previewTick: Timer?
    private var phrases = BreakPhrases()
    /// What the banners on screen say, for VoiceOver to announce. Nil while none shows.
    var bannerPhrase: String? { banners.isEmpty ? nil : countdown?.phrase }
    private let onEndBreak: () -> Void
    /// Snoozes the break for a length, or for the snooze length set if it's given none.
    private let onSnoozeBreak: (TimeInterval?) -> Void
    /// Adds seconds to the break, or takes them from it if they're negative.
    private let onMoveCountdown: (TimeInterval) -> Void
    /// Starts the break over at its full length.
    private let onRestart: () -> Void
    /// The menu of snooze lengths while it's open, so that it closes with the banner it opened from.
    private var snoozeMenu: NSMenu?

    init(defaults: UserDefaults = .standard, onEndBreak: @escaping () -> Void,
         onSnoozeBreak: @escaping (TimeInterval?) -> Void, onMoveCountdown: @escaping (TimeInterval) -> Void,
         onRestart: @escaping () -> Void) {
        self.defaults = defaults
        intensity = BorderGlowIntensity(savedIn: defaults)
        self.onEndBreak = onEndBreak
        self.onSnoozeBreak = onSnoozeBreak
        self.onMoveCountdown = onMoveCountdown
        self.onRestart = onRestart
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemWillSleep),
            name: NSWorkspace.willSleepNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(appActivated),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowBecameKey),
            name: NSWindow.didBecomeKeyNotification,
            object: nil
        )
    }

    func show(timer: BreakTimer) {
        if let countdown, !countdown.isPreview {
            update(countdown, to: timer)
            return
        }
        // A break takes the screen over from a preview, with a phrase and a timer of its own. The glow stays, and the
        // break's banner comes up in place of the preview's. With nothing on screen, there are no ticks to stop, and
        // no banners to dismiss, nor a snooze menu, which opens from one.
        stopPreviewTicks()
        dismissBanners()
        countdown = BreakCountdown(timer: timer, phrase: pickPhrase(for: timer.breakKind), isPreview: false)
        updatePanels(animated: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
    }

    /// Takes the break off the screen. A preview stays: the app hides the screen at each tick between breaks, which
    /// is when a preview runs.
    func hide() {
        guard let countdown, !countdown.isPreview else { return }
        self.countdown = nil
        updatePanels()
    }

    /// Shows a short break on every display as one would show with the settings saved, from the glow and the banner
    /// to the phrase and the short break's length counting down, until it runs out. Nothing else of a break happens:
    /// the app's timer, the menu bar, the history, the sounds, the scripts and the shortcuts don't know of it, and the
    /// phrase keeps its turn for a break. The banner's buttons act on the preview alone, while a drag of the banner
    /// saves where it is, as during a break: that's much of what a preview is for. Does nothing while a break or a
    /// preview is on screen.
    func startBreakPreview() {
        guard countdown == nil else { return }
        let now = BreakTimer.now
        let date = Date()
        var timer = BreakTimer(savedIn: defaults, now: now)
        // Nothing holds it, as a pause, a meeting, an app in front, time away or working hours would hold a break.
        // Within working hours, as the break that comes due is, the snooze button names its length.
        timer.startBreak(.short, at: now, activity: .active)
        countdown = BreakCountdown(timer: timer, phrase: pickPhrase(for: .short), isPreview: true)
        updatePanels(animated: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        schedulePreviewTick(from: date)
    }

    /// Ends the preview, as its countdown running out, its banner's Stop or Snooze, the button in Settings, closing
    /// Settings, or the Mac going to sleep do. Does nothing while there's none.
    func endBreakPreview() {
        guard let countdown, countdown.isPreview else { return }
        stopPreviewTicks()
        self.countdown = nil
        updatePanels()
    }

    /// The phrase for a break of `kind` that's starting, or for a preview of one.
    private func pickPhrase(for kind: BreakKind) -> String {
        phrases.pick(for: kind, saved: defaults.string(forKey: kind.phrasesKey), default: kind.title())
    }

    /// Shows the break on screen, or the preview, with `timer` as it is now.
    private func update(_ countdown: BreakCountdown, to timer: BreakTimer) {
        // The snooze button names its length, with an arrow beside it if there are others, and a banner is measured
        // once, as wide as its buttons need. Both can change during a break: working hours begin or end, or Settings
        // changes the snooze length or the work interval. The banners are made again then, so that none is too narrow
        // for what it shows.
        let before = countdown.buttons
        countdown.timer = timer
        if before.snoozeLength != countdown.buttons.snoozeLength
            || before.hasSnoozeChoice != countdown.buttons.hasSnoozeChoice {
            dismissBanners()
            updatePanels()
        }
        // Another app can change the cursor without moving the pointer, so the banner that holds it checks it again.
        // The others don't need the tick: banners take the cursor as the pointer comes to one, as they appear or
        // move, and as the snooze menu or the menu bar menu closes.
        CardHostingView.cursorOwner?.scheduleCursorUpdate()
    }

    /// Runs the preview on as the app's ticks run a break: its countdown and its tide move on, and it ends as it runs
    /// out, which no one else is told of.
    @objc private func tickPreview() {
        guard let countdown, countdown.isPreview else { return }
        runPreview(countdown, on: countdown.timer)
    }

    /// Shows the preview with `timer` ticked up to now, and wakes for its next tick, or ends the preview if `timer` has
    /// run out by now. Returns whether the preview runs on.
    ///
    /// A change to the preview's timer, from Settings or from its banner, goes through here too, as the app
    /// ticks its own timer after changing it. Settings leaves the timer as of its last tick, which while the banner is
    /// off can be as far back as the preview's start: a next tick timed from there would come late, and a banner
    /// turned on would show that time for a moment.
    @discardableResult
    private func runPreview(_ countdown: BreakCountdown, on timer: BreakTimer) -> Bool {
        var timer = timer
        let now = BreakTimer.now
        let date = Date()
        guard timer.tick(at: now, activity: .active) != .finished else {
            endBreakPreview()
            return false
        }
        update(countdown, to: timer)
        schedulePreviewTick(from: date)
        return true
    }

    /// Wakes for the preview's next tick, timed from its last one, as the app wakes for a break's: at each second that
    /// its banner counts down, or, while the banner is off, only as it runs out. The menu bar's countdown is the app's
    /// own, and VoiceOver reads the preview's time only on its banner.
    ///
    /// `date` is when the preview last ticked or started, read just after `BreakTimer.now`, as the app's tick reads it.
    /// The delay counts from it, so the time it took to show the preview since, such as making its banners, doesn't
    /// make the tick late. Read before `now`, it could have the tick come just before what it's for.
    private func schedulePreviewTick(from date: Date) {
        stopPreviewTicks()
        guard let countdown, countdown.isPreview,
              let delay = countdown.timer.timeUntilNextTick(menuBarCountdown: .never, menuIsOpen: false,
                                                            voiceOverIsRunning: false, showsBreakBanner: showsBanner,
                                                            at: date, nextWorkingHoursBoundary: nil)
        else { return }
        let next = Timer(fireAt: date.addingTimeInterval(delay), interval: 0, target: self,
                         selector: #selector(tickPreview), userInfo: nil, repeats: false)
        next.tolerance = 0.1
        // Also while a menu is open, such as the banner's snooze lengths, as the app's ticks do.
        RunLoop.main.add(next, forMode: .common)
        previewTick = next
    }

    private func stopPreviewTicks() {
        previewTick?.invalidate()
        previewTick = nil
    }

    /// Holds the glow on every display while its slider in Settings is dragged, from the start of the drag to the end.
    /// The drag takes over any brief preview still pending, so that the glow goes as the drag ends.
    func setGlowPreview(_ held: Bool) {
        guard isHoldingGlowPreview != held else { return }
        isHoldingGlowPreview = held
        glowPreviewEnd?.cancel()
        glowPreviewEnd = nil
        updatePanels()
    }

    /// Shows the glow on every display for a change that doesn't come from dragging its slider, such as a color or a
    /// step of the intensity from the keyboard. It goes a second after the last change. A change made with the mouse
    /// button down, as in a drag in the Colors panel, keeps it until the button comes up, so that a drag that rests on
    /// a color keeps showing it. It does nothing while a drag of the slider holds the glow.
    func previewGlowBriefly() {
        guard !isHoldingGlowPreview else { return }
        let starts = !isPreviewingGlow
        // A press after the accent color's Restore Default or a keyboard step, such as to move a window, doesn't keep
        // the glow.
        let changedWithMouseDown = NSEvent.pressedMouseButtons & 1 != 0
        glowPreviewEnd?.cancel()
        glowPreviewEnd = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            while changedWithMouseDown, !Task.isCancelled, NSEvent.pressedMouseButtons & 1 != 0 {
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard !Task.isCancelled, let self else { return }
            glowPreviewEnd = nil
            updatePanels()
        }
        // The glow on screen follows the color and the intensity by itself.
        if starts { updatePanels() }
    }

    /// Hides the glow's preview however it was shown, as when its row leaves the window or Settings closes.
    func endGlowPreview() {
        guard isPreviewingGlow else { return }
        isHoldingGlowPreview = false
        glowPreviewEnd?.cancel()
        glowPreviewEnd = nil
        updatePanels()
    }

    /// Applies the saved glow, banner and screen-sharing settings to a break, a preview of one, or the glow's preview,
    /// whichever is on screen. A preview of a break takes the lengths saved too, as the app's timer does for a break,
    /// such as for the snooze button.
    func applySettings() {
        let wasCovered = !covers.isEmpty
        intensity.value = BorderGlowIntensity.savedValue(in: defaults)
        if let countdown, countdown.isPreview {
            var timer = countdown.timer
            timer.configure(savedIn: defaults, at: BreakTimer.now)
            // Then ticked up to now, as the app's timer is. With the banner turned on or off, the preview ticks with
            // each second or only as it runs out.
            runPreview(countdown, on: timer)
        }
        updatePanels()
        // Settings stays in view when it's where the cover was just turned on.
        if !wasCovered, !covers.isEmpty, let window = NSApp.keyWindow { raise(window) }
        for panel in glows + covers + banners { panel.sharingType = sharingType }
    }

    func setGlowIntensity(_ value: Double) {
        guard value != intensity.value else { return }
        let wasOff = intensity.value == 0
        intensity.value = value
        defaults.set(value, forKey: DefaultsKey.borderGlowIntensity)
        if wasOff || value == 0 { updatePanels() }
        // The slider tracks the mouse in a nested run loop. Flush the other
        // windows' SwiftUI layout and layer updates before the next drag event.
        for panel in glows + covers {
            panel.contentView?.layoutSubtreeIfNeeded()
            panel.displayIfNeeded()
        }
        CATransaction.flush()
    }

    func resetBanners() {
        BreakCardPlacement.resetAll(in: defaults)
        NotificationCenter.default.post(name: .bannerPlacementChanged, object: nil)
        for panel in banners {
            if let card = panel.contentView as? CardHostingView, let placement = card.placement {
                panel.setFrame(placement.savedFrame, display: true)
                card.scheduleCursorUpdate()
            }
        }
    }

    @objc private func displaysChanged() {
        dismiss(&glows)
        dismiss(&covers)
        dismissBanners()
        updatePanels()
    }

    /// A preview's timer runs on `BreakTimer.now`, the Mac's uptime, which stands still while the Mac sleeps. A
    /// preview still on screen then would come back on waking, maybe hours later, with the time it had left, while the
    /// app's own timer has gone on without it. The display sleeping or the screen locking alone doesn't
    /// stop uptime, so a preview runs out then by itself.
    @objc private func systemWillSleep() {
        endBreakPreview()
    }

    /// Closes the menu of snooze lengths too, which opens from a banner.
    private func dismissBanners() {
        snoozeMenu?.cancelTrackingWithoutAnimation()
        isDismissingBanners = true
        dismiss(&banners)
        isDismissingBanners = false
    }

    /// Takes the covers away, and puts the windows that were above them back at their own levels.
    private func uncover() {
        dismiss(&covers)
        raisedWindows.lower()
    }

    /// Anything of bradipo's that takes the keyboard while the screen is covered, such as Settings or an alert, comes
    /// above the cover, as it would be typed into unseen. A window that was already open as the cover came up is
    /// covered like any other app's, until it's asked for again. It's raised on the run loop's next turn, as
    /// `runModal()` sets its window's level after giving it the keyboard.
    @objc private func windowBecameKey(_ notification: Notification) {
        guard !covers.isEmpty, !isDismissingBanners, let window = notification.object as? NSWindow,
              !(window is ReminderPanel) else { return }
        perform(#selector(raise), with: window, afterDelay: 0, inModes: [.default, .modalPanel])
    }

    @objc private func raise(_ window: NSWindow) {
        guard !covers.isEmpty else { return }
        // A sheet shows over its window. The Colors panel, which the accent color's well opens, doesn't take the
        // keyboard as it opens, so it's raised ahead of that.
        for window in [window.sheetParent, window, window is SettingsWindow ? NSColorPanel.shared : nil] {
            if let window { raisedWindows.raise(window) }
        }
    }

    /// An app that comes to the front while the screen is covered, as with Command-Tab, takes the keyboard. So does a
    /// menu bar app that opens a window.
    @objc private func appActivated(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if app != .current { takeKeyboardSoon() }
    }

    /// Has a banner take the keyboard while the screen is covered, once the break has faded in and an app being
    /// activated has had `settling` to finish, as its window would otherwise take the keyboard right back. It waits for
    /// an open menu to close. Does nothing while the screen isn't covered.
    func takeKeyboardSoon(settling: TimeInterval = 0.1) {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(takeKeyboard), object: nil)
        guard !covers.isEmpty else { return }
        perform(#selector(takeKeyboard), with: nil, afterDelay: max(settling, keyboardDue - BreakTimer.now),
                inModes: [.default, .modalPanel])
    }

    /// Gives the keyboard to the banner on the active display, so that nobody types into an app they can't see, Esc
    /// stops the break, and VoiceOver finds the banner. The app in front stays in front, and macOS gives it the
    /// keyboard back as the banner goes. A window above the cover keeps the keyboard: one of bradipo's, or one of the
    /// app in front, such as a launcher, a password prompt or a game that covers even the menu bar.
    @objc private func takeKeyboard() {
        guard !covers.isEmpty else { return }
        if let window = NSApp.keyWindow, !(window is ReminderPanel), window.level > .breakCover { return }
        if let app = NSWorkspace.shared.frontmostApplication, app != .current,
           ActivityMonitor.hasWindowAboveBreakCover(app.processIdentifier) { return }
        (banners.first { $0.screen == NSScreen.main } ?? banners.first)?.makeKey()
    }

    private func dismiss(_ panels: inout [ReminderPanel]) {
        // One that has the keyboard would otherwise hand it to the next.
        panels.forEach { $0.takesKeyboard = false }
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    private func updatePanels(animated: Bool = false) {
        var added: [ReminderPanel] = []
        if !coversScreen || countdown == nil {
            uncover()
        } else if covers.isEmpty {
            covers = NSScreen.screens.map { screen in
                ReminderPanel(content: GlowHostingView(rootView: ScreenGlow(intensity: intensity, coversScreen: true)),
                              frame: screen.frame, role: .cover)
            }
            added += covers
        }
        if intensity.value == 0 || !covers.isEmpty || (countdown == nil && !isPreviewingGlow) {
            dismiss(&glows)
        } else if glows.isEmpty {
            glows = NSScreen.screens.map { screen in
                ReminderPanel(content: GlowHostingView(rootView: ScreenGlow(intensity: intensity)),
                              frame: screen.frame, role: .glow)
            }
            added += glows
        }

        if showsBanner, let countdown {
            if banners.isEmpty {
                banners = NSScreen.screens.map { makeBanner(on: $0, countdown: countdown) }
                added += banners
                // The break picked its phrase as it started, but it takes its turn only once someone can see it. A
                // preview's phrase doesn't take one: the next break can show it too.
                if !banners.isEmpty, !countdown.isPreview {
                    phrases.markShown(countdown.phrase, for: countdown.timer.breakKind)
                }
            }
        } else {
            dismissBanners()
        }
        for banner in banners {
            banner.level = covers.isEmpty ? .floating : .aboveBreakCover(.floating)
            banner.takesKeyboard = !covers.isEmpty
        }
        guard !added.isEmpty else { return }
        // AppKit lists visible windows front to back on the active Space.
        // Insert each new glow immediately below the backmost break card.
        let anchor = NSWindow.windowNumbers()?.last { number in
            banners.contains { $0.windowNumber == number.intValue }
        }
        for panel in added {
            panel.sharingType = sharingType
            panel.alphaValue = animated ? 0 : 1
            if let anchor, glows.contains(panel) {
                panel.order(.below, relativeTo: anchor.intValue)
            } else {
                (panel.contentView as? CardHostingView)?.appears()
                panel.orderFrontRegardless()
            }
        }
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.fadeDuration
                added.forEach { $0.animator().alphaValue = 1 }
            } completionHandler: { [weak self] in
                Task { @MainActor in self?.refreshBannerCursor() }
            }
        } else {
            refreshBannerCursor()
        }
        takeKeyboardSoon(settling: 0)
    }

    /// What a banner's button asks of the break or the preview it shows.
    enum BannerAction {
        case stop
        /// For a length, or for the snooze length set if it's given none.
        case snooze(for: TimeInterval?)
        /// Adds seconds to the countdown, or takes them from it if they're negative.
        case moveCountdown(by: TimeInterval)
        case restart
    }

    /// Does what a banner's button asks of `countdown`, the break or the preview the banner shows, if that's still the
    /// one on screen. Every button of a banner but the snooze arrow comes through here, clicked or pressed by
    /// VoiceOver, and so does each length in the arrow's menu. VoiceOver might still press a banner that's gone, such
    /// as a preview's after a break has taken its place, whose Stop would otherwise stop the break.
    private func act(_ action: BannerAction, for countdown: BreakCountdown) {
        guard self.countdown === countdown else { return }
        switch action {
        case .stop: endBreak()
        case .snooze(let length): snoozeBreak(for: length)
        case .moveCountdown(let seconds): moveCountdown(by: seconds)
        case .restart: restart(countdown)
        }
    }

    /// What the buttons of a banner that shows `countdown` do, which acts on it alone.
    private func actions(for countdown: BreakCountdown) -> (BannerAction) -> Void {
        { [weak self] in self?.act($0, for: countdown) }
    }

    /// What the buttons of a banner of the break or the preview on screen do, as its card has them, for the tests,
    /// which press them as VoiceOver does without putting the banner on screen. Nil while neither is on screen.
    var bannerActions: ((BannerAction) -> Void)? { countdown.map { makeCard(for: $0).rootView.act } }

    /// What a click on each button of a banner of the break or the preview on screen does, as its card has it, for the
    /// tests, which click them without putting the banner on screen. Nil while neither is on screen.
    var bannerClick: ((BreakCardPointer.Button) -> Void)? {
        countdown.map { countdown in
            let card = makeCard(for: countdown)
            return { card.onClick?($0) }
        }
    }

    /// Stops the break on screen, as the banner's Stop asks, or ends the preview.
    private func endBreak() {
        if countdown?.isPreview == true { endBreakPreview() } else { onEndBreak() }
    }

    /// Snoozes the break on screen for `length`, or for the snooze length set, as the banner asks. A preview isn't
    /// a break that can come back, so a snooze ends it, as Stop does.
    private func snoozeBreak(for length: TimeInterval?) {
        if countdown?.isPreview == true { endBreakPreview() } else { onSnoozeBreak(length) }
    }

    /// Adds `seconds` to the break on screen, or takes them from it, as the banner's − and + ask. A preview's own
    /// timer moves as the app's would, and VoiceOver reads the time it's left with, as it does for a break.
    ///
    /// The preview ticks after the move, also one its timer turns down, as the app's timer does. The banner shows the
    /// time and the buttons as of the last tick, so a move turned down since, such as − at 1:01 a second later, would
    /// otherwise leave 1:01 on it, with − still enabled, until the next tick.
    private func moveCountdown(by seconds: TimeInterval) {
        guard let countdown, countdown.isPreview else {
            onMoveCountdown(seconds)
            return
        }
        var timer = countdown.timer
        let moved = timer.moveCountdown(by: seconds, at: BreakTimer.now)
        // The tick comes first, so that it runs whatever the move did. VoiceOver reads nothing for a move turned down,
        // as for a break's, nor for one that leaves the preview a fraction of a second, which the tick then ends, as
        // the app's tick ends a break: there's no time to read then.
        guard runPreview(countdown, on: timer), moved else { return }
        NSApp.announce(countdown.timer.spokenRemainingTime())
    }

    private func restart(_ countdown: BreakCountdown) {
        guard countdown.isPreview else {
            onRestart()
            return
        }
        var timer = countdown.timer
        timer.restart(at: BreakTimer.now)
        if runPreview(countdown, on: timer) {
            NSApp.announce(countdown.timer.spokenRemainingTime())
        }
    }

    /// Does what a click on `card` asks, as VoiceOver's press of the same button would.
    private func clicked(_ button: BreakCardPointer.Button, on card: CardHostingView) {
        switch button {
        case .stop: card.rootView.act(.stop)
        case .snooze: card.rootView.act(.snooze(for: nil))
        case .removeMinute, .addMinute:
            if let step = button.countdownStep { card.rootView.act(.moveCountdown(by: step)) }
        case .restart: card.rootView.act(.restart)
        // Return the click to macOS before entering menu tracking. While an alert or a file chooser waits for an
        // answer, the run loop runs only the modal panel mode. Queued in the default mode alone, the menu would open
        // by itself once the window is answered.
        case .snoozeFor:
            perform(#selector(chooseSnoozeLength(on:)), with: card, afterDelay: 0, inModes: [.default, .modalPanel])
        }
    }

    /// Opens the menu of other lengths to snooze this break for, along the snooze button of the banner whose arrow was
    /// clicked. The snooze length set isn't among them: the snooze button uses that one, and Settings changes it.
    @objc private func chooseSnoozeLength(on banner: NSView) {
        // The break can have ended since the click, or the banner can have gone, as when a display is unplugged.
        guard snoozeMenu == nil, let card = banner as? CardHostingView, card.window?.isVisible == true,
              let button = card.snoozeButtonOnScreen, let placement = card.placement,
              let menu = makeSnoozeMenu(from: card)
        else { return }
        let top = placement.menuTop(by: button, menuHeight: menu.size.height)
        snoozeMenu = menu
        // Returns once the menu closes. Ticks go on meanwhile, so the break can end with the menu open.
        menu.popUp(positioning: nil, at: NSPoint(x: button.minX, y: top), in: nil)
        snoozeMenu = nil
        // The menu takes the pointer's events while it's open, so the banners haven't seen where it went, or set the
        // cursor for it.
        for panel in banners { (panel.contentView as? CardHostingView)?.pointerMoved() }
        refreshBannerCursor()
    }

    /// The menu of the lengths other than the snooze length set, which `card`'s arrow opens. Each length goes to the
    /// card, as its buttons do, so it snoozes only the break or the preview the card shows. Nil unless a break or a
    /// preview that can be snoozed is on screen.
    private func makeSnoozeMenu(from card: CardHostingView) -> NSMenu? {
        guard let timer = countdown?.timer, timer.canSnooze else { return nil }
        let menu = NSMenu()
        menu.addSnoozeLengths(of: timer, action: #selector(snooze(for:)), target: self)
        for item in menu.items { item.representedObject = card }
        return menu
    }

    /// The menu of snooze lengths that the arrow of a banner of the break or the preview on screen opens, for the
    /// tests, which choose from it without putting the banner or the menu on screen. Nil unless a break or a preview
    /// that can be snoozed is on screen.
    var snoozeLengthsMenu: NSMenu? { countdown.flatMap { makeSnoozeMenu(from: makeCard(for: $0)) } }

    @objc private func snooze(for item: NSMenuItem) {
        (item.representedObject as? CardHostingView)?.rootView.act(.snooze(for: TimeInterval(item.tag)))
    }

    /// While an alert or a file chooser waits for an answer, AppKit greys out a menu item unless its target works then,
    /// as this one does for the snooze lengths.
    @objc private var worksWhenModal: Bool { true }

    private func makeBanner(on screen: NSScreen, countdown: BreakCountdown) -> ReminderPanel {
        let card = makeCard(for: countdown)
        // AppKit's tooltip rather than SwiftUI's help on the card. SwiftUI makes the help of a group its role, so
        // VoiceOver would call the banner "drag an edge or corner…" instead of a group. SwiftUI also gave the card's
        // help, not a button's own, at the snooze arrow and at the buttons that take and add a minute or restart.
        card.toolTip = String(bradipo: "Drag an edge or corner to resize. Drag the center to move.")
        let size = card.fittingSize
        let placement = BreakCardPlacement(displayID: screen.bannerDisplayID, visibleFrame: screen.visibleFrame,
                                           cardSize: size, defaults: defaults)
        card.placement = placement
        card.sizingOptions = []
        card.rootView.naturalSize = size
        let panel = ReminderPanel(content: card, frame: placement.savedFrame, role: .banner)
        panel.onEscape = { [weak card] in card?.rootView.act(.stop) }
        return panel
    }

    /// The card of a banner that shows `countdown`. What VoiceOver presses goes where a click does, to the break or to
    /// the preview it shows.
    private func makeCard(for countdown: BreakCountdown) -> CardHostingView {
        let card = CardHostingView(rootView: BreakCard(countdown: countdown, pointer: CardPointer(),
                                                       act: actions(for: countdown)))
        card.onClick = { [weak self, weak card] button in
            if let card { self?.clicked(button, on: card) }
        }
        return card
    }

    /// Sets the cursor again for a pointer on a banner: once the banners have come up, as the foreground app can take
    /// the cursor back while they appear, and after a menu kept the pointer's events from them.
    func refreshBannerCursor() {
        for panel in banners { (panel.contentView as? CardHostingView)?.scheduleCursorUpdate() }
    }
}

/// What the break screen shows, which the row in Settings that previews a break follows: it offers a preview while
/// neither a break nor a preview is on screen, and ends the preview that is.
@Observable @MainActor
final class BreakScreen {
    enum Content {
        /// A break, as the app's timer runs one, whatever of it the settings show.
        case `break`
        /// A preview of a break, on a timer of its own.
        case preview
    }

    /// Nil while neither is on screen.
    fileprivate(set) var showing: Content?
}

extension Notification.Name {
    /// Posted after a banner's saved size or position changes: when a drag ends or is cut short, and after a reset.
    static let bannerPlacementChanged = Notification.Name("bannerPlacementChanged")
}

private extension NSScreen {
    var bannerDisplayID: String {
        cgDirectDisplayID.flatMap { CGDisplayCreateUUIDFromDisplayID($0) }
            .map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String } ?? localizedName
    }
}

extension NSWindow.Level {
    /// Hides every app and the Dock, but never the menu bar: with it, bradipo's menu is always there to end a break or
    /// quit bradipo from, whatever else happens.
    static let breakCover = Self(Int(CGWindowLevelForKey(.dockWindow)) + 1)

    /// The level above the cover for a window usually at `level`. Windows keep their order there, with the banner and
    /// alerts above Settings, and stay below the menu bar.
    static func aboveBreakCover(_ level: Self) -> Self {
        Self(min(breakCover.rawValue + 1 + level.rawValue, mainMenu.rawValue - 1))
    }
}

/// bradipo's own windows brought above a break that covers the screen, with the level that each goes back to.
@MainActor
struct RaisedWindows {
    private var levels: [(window: NSWindow, level: NSWindow.Level)] = []

    /// The window's level says whether it's above the cover, not whether it was raised before: `runModal()` can set it
    /// back. A sheet has the level of its window, and AppKit keeps it so, which leaves nothing to put back.
    mutating func raise(_ window: NSWindow) {
        guard window.level <= .breakCover else { return }
        if !levels.contains(where: { $0.window === window }) { levels.append((window, window.level)) }
        window.level = .aboveBreakCover(window.level)
    }

    mutating func lower() {
        for (window, level) in levels { window.level = level }
        levels.removeAll()
    }
}

/// A panel of a break on one display, which never brings bradipo to the front.
final class ReminderPanel: NSPanel {
    enum Role { case glow, cover, banner }

    /// Whether the panel can have the keyboard, as a banner does over a cover. Otherwise it's left to the app in use.
    var takesKeyboard = false
    /// What Esc does while the panel has the keyboard. Every other key does nothing.
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool { takesKeyboard }
    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown { press(event) } else { super.sendEvent(event) }
    }

    /// Shortcuts, such as Command-Q, come here before the main menu, which would otherwise quit bradipo with its
    /// Settings open under the cover. They're meant for an app that can't be seen, so they do nothing either.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard takesKeyboard else { return super.performKeyEquivalent(with: event) }
        press(event)
        return true
    }

    /// An Esc held down since before the panel had the keyboard was meant for an app.
    private func press(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if event.keyCode == UInt16(kVK_Escape), modifiers.isEmpty, !event.isARepeat { onEscape?() }
    }

    override func orderOut(_ sender: Any?) {
        let card = contentView as? CardHostingView
        card?.endDrag()
        card?.releaseCursor()
        super.orderOut(sender)
    }

    init(content: NSView, frame: NSRect, role: Role) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = role == .banner
        hidesOnDeactivate = false
        // A cover takes the clicks, so that they don't reach what it hides, and does nothing with them.
        ignoresMouseEvents = role == .glow
        acceptsMouseMovedEvents = role == .banner
        // While an alert or a file chooser waits for an answer, AppKit drops the clicks on bradipo's other windows.
        // The banner takes them anyway, so that its buttons work and it can be dragged then too.
        worksWhenModal = role == .banner
        if role == .banner {
            setAccessibilityLabel(String(bradipo: "Break reminder"))
        } else {
            setAccessibilityElement(false)
        }
        animationBehavior = .none
        level = role == .cover ? .breakCover : .floating
        collectionBehavior = [
            .canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary,
            .stationary, .ignoresCycle,
        ]
        contentView = content
        setFrame(frame, display: true)
    }
}

private final class CardHostingView: NSHostingView<BreakCard> {
    private typealias ResizeHandle = BreakCardPlacement.ResizeHandle
    private struct Grab {
        let pointer: NSPoint
        let frame: NSRect
        let handle: ResizeHandle?
    }

    var placement: BreakCardPlacement?
    var onClick: ((BreakCardPointer.Button) -> Void)?
    private var grab: Grab?
    private var isDragging = false
    private var refreshPending = false
    /// The banner that set the cursor, until it finds the pointer gone from it, it goes away, or another banner takes
    /// it.
    private(set) static weak var cursorOwner: CardHostingView?
    private lazy var hoverArea = NSTrackingArea(
        rect: .zero, options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited, .mouseMoved],
        owner: self, userInfo: nil
    )

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // Route every click on the banner, buttons, label and resize border alike, to this view. A press on a button can
    // then still turn into a drag that moves the banner.
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }

    /// A point of this view as the card measures it, which is from its top-left corner, as SwiftUI does.
    private func cardPoint(_ point: NSPoint) -> CGPoint {
        isFlipped ? point : CGPoint(x: point.x, y: bounds.height - point.y)
    }

    /// Where the snooze button is on screen, with its arrow, for the menu that opens along it.
    var snoozeButtonOnScreen: NSRect? {
        let frames = rootView.pointer.frames
        guard let window, let snooze = frames[.snooze] else { return nil }
        let drawn = frames[.snoozeFor].map(snooze.union) ?? snooze
        let frame = isFlipped ? drawn : NSRect(x: drawn.minX, y: bounds.height - drawn.maxY,
                                               width: drawn.width, height: drawn.height)
        return window.convertToScreen(convert(frame, to: nil))
    }

    /// Tells the card what the pointer did, and leaves the card alone if that changes nothing it draws: setting
    /// what it already has would still redraw it.
    @discardableResult
    private func updatePointer<Result>(_ change: (inout BreakCardPointer, [BreakCardPointer.Button: CGRect]) -> Result)
        -> Result {
        let pointer = rootView.pointer
        var state = pointer.state
        let result = change(&state, pointer.frames)
        if state != pointer.state { pointer.state = state }
        return result
    }

    private func resizeHandle(at point: NSPoint) -> ResizeHandle? {
        guard bounds.contains(point) else { return nil }
        let left = point.x - bounds.minX
        let right = bounds.maxX - point.x
        let top = isFlipped ? point.y - bounds.minY : bounds.maxY - point.y
        let bottom = bounds.height - top

        // Leave a straight section of each edge available even on the smallest banner.
        // The corner zones and the 8 pt edge bands cover BreakCard's 29 pt rounded corners, so every
        // point in bounds is either the card or a resize handle. The cursors rely on that: off a handle,
        // it's the open hand, or the arrow on a button.
        let cornerReach = min(20, bounds.width / 3, bounds.height / 3)
        if min(left, right) < cornerReach, min(top, bottom) < cornerReach {
            if left < right { return top < bottom ? .topLeft : .bottomLeft }
            return top < bottom ? .topRight : .bottomRight
        }
        let border: CGFloat = 8
        if min(left, right) < border { return left < right ? .left : .right }
        if min(top, bottom) < border { return top < bottom ? .top : .bottom }
        return nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        // The break panel isn't key, even when the pointer is over it, unless it's over a cover.
        if !trackingAreas.contains(hoverArea) { addTrackingArea(hoverArea) }
    }

    private func resizeCursor(for handle: ResizeHandle) -> NSCursor {
        let position: NSCursor.FrameResizePosition = switch handle {
        case .left: .left
        case .right: .right
        case .top: .top
        case .bottom: .bottom
        case .bottomLeft: .bottomLeft
        case .bottomRight: .bottomRight
        case .topLeft: .topLeft
        case .topRight: .topRight
        }
        return .frameResize(position: position, directions: .all)
    }

    // AppKit normally leaves the visible cursor to the foreground app. Resolve
    // this optional WindowServer property at runtime so dragging still works
    // if a future macOS version removes it.
    private static let allowBackgroundCursor: ((Bool) -> Void)? = {
        typealias ConnectionID = @convention(c) () -> Int32
        typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
        guard let quartz = CFBundleGetBundleWithIdentifier("com.apple.CoreGraphics" as CFString),
              let idSymbol = CFBundleGetFunctionPointerForName(quartz, "CGSMainConnectionID" as CFString),
              let setSymbol = CFBundleGetFunctionPointerForName(quartz, "CGSSetConnectionProperty" as CFString)
        else { return nil }

        let connection = unsafeBitCast(idSymbol, to: ConnectionID.self)()
        let setProperty = unsafeBitCast(setSymbol, to: SetProperty.self)
        return { enabled in
            _ = setProperty(connection, connection, "SetsCursorInBackground" as CFString,
                            enabled ? kCFBooleanTrue : kCFBooleanFalse)
        }
    }()

    func releaseCursor() {
        guard Self.cursorOwner === self else { return }
        Self.allowBackgroundCursor?(false)
        Self.cursorOwner = nil
    }

    func scheduleCursorUpdate() {
        guard !refreshPending else { return }
        refreshPending = true
        // The foreground app can reset the cursor as WindowServer delivers
        // pointer or geometry changes. Reapply it after that event settles.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(50)) { [weak self] in
            self?.refreshCursor()
        }
    }

    /// Where `pointer`, a place on screen, is in this view, if it's on the banner with nothing in front of the banner
    /// there.
    private func pointOnBanner(_ pointer: NSPoint) -> NSPoint? {
        guard let window, window.isVisible, window.frame.contains(pointer),
              NSWindow.windowNumber(at: pointer, belowWindowWithWindowNumber: 0) == window.windowNumber
        else { return nil }
        return convert(window.convertPoint(fromScreen: pointer), from: nil)
    }

    private func refreshCursor() {
        refreshPending = false
        guard let local = pointOnBanner(NSEvent.mouseLocation) else {
            releaseCursor()
            return
        }

        if Self.cursorOwner !== self {
            Self.allowBackgroundCursor?(true)
            Self.cursorOwner = self
        }
        if let grab, isDragging {
            (grab.handle.map(resizeCursor) ?? .closedHand).set()
        } else if let handle = resizeHandle(at: local) {
            resizeCursor(for: handle).set()
        } else if rootView.pointer.state.isOver,
                  BreakCardPointer.button(at: cardPoint(local), in: rootView.pointer.frames) != nil {
            NSCursor.arrow.set()
        } else {
            NSCursor.openHand.set()
        }
    }

    /// Tells the card where the pointer is now. It's for the pointer's own events, and for a menu that kept them
    /// from the banner while it was open. AppKit also says the pointer entered a banner that comes up under it at
    /// rest, and the card keeps showing its phrase then, until the pointer moves.
    func pointerMoved() {
        let location = NSEvent.mouseLocation
        let point = pointOnBanner(location).map(cardPoint)
        updatePointer { state, frames in state.moved(to: point, onScreen: location, over: frames) }
    }

    /// Tells the card it comes up on screen now, so that it shows its phrase until the pointer moves from where it is.
    func appears() {
        updatePointer { state, _ in state.appears(withPointerAt: NSEvent.mouseLocation) }
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        pointerMoved()
        scheduleCursorUpdate()
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        pointerMoved()
        scheduleCursorUpdate()
    }

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        guard event.trackingArea === hoverArea else { return }
        releaseCursor()
        pointerMoved()
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let point = event.locationInWindow
        let local = convert(point, from: nil)
        let handle = resizeHandle(at: local)
        grab = Grab(pointer: window.convertPoint(toScreen: point), frame: dragStart(in: window), handle: handle)
        isDragging = false
        updatePointer { state, frames in
            state.pressBegan(at: cardPoint(local), onResizeHandle: handle != nil, repeatsClick: event.clickCount > 1,
                             over: frames)
        }
    }

    /// Where a drag starts: the saved frame, which the window shows rounded to whole points, so that a length the drag
    /// leaves alone stays as saved. AppKit can round the origin down and the far edge up, so each edge is compared. If
    /// the saved frame has changed since, for example by a drag on another display with the same ID, it's the window's.
    private func dragStart(in window: NSWindow) -> CGRect {
        let shown = window.frame
        guard let saved = placement?.savedFrame,
              abs(saved.minX - shown.minX) < 1, abs(saved.maxX - shown.maxX) < 1,
              abs(saved.minY - shown.minY) < 1, abs(saved.maxY - shown.maxY) < 1
        else { return shown }
        return saved
    }

    override func mouseDragged(with event: NSEvent) {
        updateDrag(at: event.locationInWindow)
    }

    private func updateDrag(at point: NSPoint) {
        guard let window, window.isVisible, let grab, let placement else { return }
        let pointer = window.convertPoint(toScreen: point)
        let delta = CGVector(dx: pointer.x - grab.pointer.x, dy: pointer.y - grab.pointer.y)
        guard isDragging || hypot(delta.dx, delta.dy) >= 4 else { return }
        if !isDragging {
            isDragging = true
            updatePointer { state, _ in state.dragBegan() }
        }
        if let handle = grab.handle {
            window.setFrame(placement.resize(grab.frame, from: handle, by: delta), display: true)
        } else {
            window.setFrameOrigin(placement.move(to: grab.frame.offsetBy(dx: delta.dx, dy: delta.dy).origin))
        }
        scheduleCursorUpdate()
    }

    /// Ends the press where the pointer let go, or with no place if the banner went away under it. Returns the
    /// button that was clicked, if any.
    ///
    /// Also for a break that ends while its banner is held. No mouse-up follows then, and the drag has
    /// already saved the banner's new place.
    @discardableResult
    func endDrag(at point: NSPoint? = nil) -> BreakCardPointer.Button? {
        guard grab != nil else { return nil }
        grab = nil
        let place = point.flatMap { bounds.contains($0) ? cardPoint($0) : nil }
        let clicked = updatePointer { state, frames in state.pressEnded(at: place, over: frames) }
        guard isDragging else { return clicked }
        isDragging = false
        NotificationCenter.default.post(name: .bannerPlacementChanged, object: nil)
        return clicked
    }

    override func mouseUp(with event: NSEvent) {
        guard grab != nil else { return }
        updateDrag(at: event.locationInWindow)
        // Only a button clicks. Anywhere else, the banner is something to hold and move, so a stray click on it
        // doesn't end the break.
        let clicked = endDrag(at: convert(event.locationInWindow, from: nil))
        scheduleCursorUpdate()
        if let clicked, window?.isVisible == true { onClick?(clicked) }
    }
}

/// What the pointer is doing on one display's banner. The banner's view tracks it, and its card draws it.
@Observable @MainActor
private final class CardPointer {
    var state = BreakCardPointer()
    /// Where the card draws each button, measured from its top-left corner. Only the banner's view reads them: for
    /// the button at the pointer, and for where the snooze button's menu opens. So a change redraws nothing.
    @ObservationIgnored var frames: [BreakCardPointer.Button: CGRect] = [:]
}

/// What the banner's buttons show, including the choices they offer VoiceOver. Observed separately from the time
/// so that a tick only redraws the buttons when one changes, such as when a minute can no longer be taken away.
struct BannerButtons: Equatable {
    let breakKind: BreakKind
    let snoozeLength: TimeInterval?
    let otherSnoozeLengths: [TimeInterval]
    var hasSnoozeChoice: Bool { !otherSnoozeLengths.isEmpty }
    let canSnooze: Bool
    private let canRemoveMinute: Bool
    private let canAddMinute: Bool

    init(_ timer: BreakTimer) {
        breakKind = timer.breakKind
        snoozeLength = timer.snoozeLength
        otherSnoozeLengths = timer.otherSnoozeLengths
        canSnooze = timer.canSnooze
        canRemoveMinute = timer.canMoveCountdown(by: -BreakTimer.countdownStep)
        canAddMinute = timer.canMoveCountdown(by: BreakTimer.countdownStep)
    }

    func minuteButtonEnabled(_ button: BreakCardPointer.Button) -> Bool {
        switch button {
        case .removeMinute: canRemoveMinute
        case .addMinute: canAddMinute
        default: false
        }
    }
}

@Observable @MainActor
final class BreakCountdown {
    var timer: BreakTimer {
        didSet { buttons = BannerButtons(timer) }
    }
    private(set) var buttons: BannerButtons
    /// What the banner says. A break keeps the phrase it starts with, which every display shows, also if the banner
    /// only shows once it's turned on during the break.
    let phrase: String
    /// Whether it's a preview of a break, which runs on its own timer, rather than the break the app's timer runs.
    let isPreview: Bool

    init(timer: BreakTimer, phrase: String, isPreview: Bool) {
        self.timer = timer
        buttons = BannerButtons(timer)
        self.phrase = phrase
        self.isPreview = isPreview
    }
}

private struct ScreenGlow: View {
    @AppStorage(DefaultsKey.accentColor) private var accent = BreakAccent.mistBlue
    let intensity: BorderGlowIntensity
    /// Whether it's drawn on an opaque color, which hides what's on the display.
    var coversScreen = false

    var body: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .stroke(accent.glow.opacity(intensity.opacity), lineWidth: intensity.lineWidth)
            .blur(radius: intensity.blurRadius)
            .background(coversScreen ? accent.cover : .clear)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The glow's panel is left out for VoiceOver, and so is the cover's, but a hosting view is an element even when all it
/// shows is hidden. It would take the panel's place among bradipo's windows, as an empty group as large as the screen.
/// A hosting view ignores `setAccessibilityElement(false)`, so this overrides `isAccessibilityElement()` instead.
private final class GlowHostingView: NSHostingView<ScreenGlow> {
    override func isAccessibilityElement() -> Bool { false }
}

private struct BreakCard: View {
    let countdown: BreakCountdown
    let pointer: CardPointer
    /// What the card's buttons do, pressed by VoiceOver here or clicked, which the banner's view tracks and hands on to
    /// it, as each length of the snooze arrow's menu does.
    let act: (BreakOverlay.BannerAction) -> Void
    var naturalSize: CGSize?

    private static let sloth = NSImage(named: "Sloth.svg")
    /// The coordinate space that buttons are measured in: the whole card's, whatever scale the label is drawn at.
    /// It's read where the buttons are measured, which isn't on the main actor.
    private nonisolated static let space = "card"
    /// The widest the phrase can be at the banner's natural size. A phrase can be any length. Left alone, the banner
    /// would grow to the display's width and then shrink its text to fit. So a phrase wider than this goes on to a
    /// second line, which the banner is tall enough for, and ends in an ellipsis if it's longer still. A line takes
    /// about 60 Latin letters, and fewer of wider characters.
    private static let phraseLimit: CGFloat = 480
    @AppStorage(DefaultsKey.accentColor) private var accent = BreakAccent.mistBlue
    @Environment(\.colorSchemeContrast) private var contrast
    private let cream = Color(red: 0.97, green: 0.96, blue: 0.89)
    /// The blue behind the sloth in the app icon, as in scripts/make-icon.swift. The sloth's face is cream, so it would
    /// fade into a cream circle.
    private let sky = Color(red: 142 / 255, green: 210 / 255, blue: 253 / 255)
    private let shape = RoundedRectangle(cornerRadius: 29)

    var body: some View {
        Group {
            if let naturalSize {
                GeometryReader { area in
                    let widthScale = area.size.width / naturalSize.width
                    let heightScale = area.size.height / naturalSize.height
                    let scale = min(widthScale, heightScale)
                    // In a banner stretched wider than its height scales it, a phrase that needs more room takes
                    // it, with the label growing up to the banner's width, so the banner shows more of a long
                    // phrase, on fewer lines. Any other banner keeps the phrase within its limit, scaled, so that
                    // its lines break where they do at the natural size. The row is a little wider than that, as
                    // the natural width is rounded up to a whole point, and scaled up, that's room enough to move
                    // a word up a line.
                    let stretched = widthScale > heightScale
                    let phraseWidth = stretched ? .infinity : Self.phraseLimit * scale
                    // The label is at least its natural width scaled, so the sloth, the divider and the time stay
                    // where scaling puts them, also where the label would like to be narrower, as it can: font
                    // widths needn't change in proportion to their point size, and the natural width is rounded
                    // up, so even at the natural size it would like a fraction of a point less. With a short
                    // phrase, the sloth and the time would then sit a quarter of a point in from their places.
                    // Unstretched, that's the banner's width, given as such: the natural width scaled can come
                    // out a rounding error short of it, which would have the label measured at every tick.
                    PreferredWidth(minimum: stretched ? naturalSize.width * scale : area.size.width) {
                        label(scale: scale, phraseWidth: phraseWidth)
                    }
                    .frame(width: area.size.width, height: area.size.height)
                }
            } else {
                label(scale: 1, phraseWidth: Self.phraseLimit).fixedSize()
            }
        }
        .background {
            Tide(countdown: countdown, tint: accent.tide)
                // Drains towards the right in a right-to-left interface, as the banner's other contents are mirrored.
                .flipsForRightToLeftLayoutDirection(true)
                // The time left says what the shade shows, so VoiceOver has no reason to stop on its view.
                .accessibilityHidden(true)
                .clipShape(shape)
                .allowsHitTesting(false)
        }
        .background(accent.background, in: shape)
        .overlay { shape.strokeBorder(cream.opacity(0.24), lineWidth: 1) }
        // Give the window server a hit target even at the transparent-looking corners.
        .background(Color.black.opacity(0.01))
        .contentShape(Rectangle())
        .coordinateSpace(.named(Self.space))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(countdown.buttons.breakKind.title())
    }

    /// Draws text and symbols at their displayed size so they stay sharp as the banner grows.
    /// - Parameters:
    ///   - scale: The displayed size as a multiple of the label's natural size.
    ///   - phraseWidth: The widest the phrase can be.
    private func label(scale: CGFloat, phraseWidth: CGFloat) -> some View {
        HStack(spacing: 12 * scale) {
            if let sloth = Self.sloth {
                Image(nsImage: sloth)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 36 * scale, height: 36 * scale)
                    .frame(width: 42 * scale, height: 42 * scale)
                    .background(sky, in: Circle())
                    .accessibilityHidden(true)
            }
            // The buttons take the phrase's place once the pointer has moved onto the banner. The banner is as wide
            // as the wider of the two needs, so that it's the same size with either. They fade in place: the banner's
            // view finds the button at the pointer by where each is drawn, which mustn't move meanwhile.
            ZStack(alignment: .leading) {
                WidthLimit(width: phraseWidth) {
                    Text(verbatim: countdown.phrase)
                        .font(.system(size: 16 * scale, weight: .semibold, design: .rounded))
                        .foregroundStyle(cream)
                        .lineLimit(2)
                }
                .opacity(pointer.state.isOver ? 0 : 1)
                .accessibilityHidden(true)
                buttons(scale: scale)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.easeOut(duration: 0.18), value: pointer.state.isOver)
            Rectangle()
                .fill(accent.divider.opacity(0.40))
                .frame(width: scale, height: 18 * scale)
            // Adding minutes can take a break under 10:00 past it, which takes another digit. The banner is measured
            // once, so it keeps room for one from the start, beside the divider, and the buttons don't shrink or move
            // as the digit comes.
            BannerTime(countdown: countdown, scale: scale, color: accent.countdown)
        }
        .padding(.leading, (Self.sloth == nil ? 20 : 8) * scale)
        .padding(.trailing, 20 * scale)
        .frame(height: 58 * scale)
    }

    private func buttons(scale: CGFloat) -> some View {
        let buttons = countdown.buttons
        let snooze = String(bradipo: "Snooze")
        let timedSnooze = buttons.snoozeLength.map { StatusText.snoozeTitle(lasting: $0) }
        let spokenSnooze = buttons.snoozeLength.map(snoozeDescription) ?? String(bradipo: "Snooze until working hours")
        let stop = String(bradipo: "Stop")
        let end = buttons.breakKind == .short ? String(bradipo: "End short break") : String(bradipo: "End long break")
        let restart = String(bradipo: "Restart Timer")
        let restartArrow = "arrow.counterclockwise"
        return HStack(spacing: 6 * scale) {
            capsule(scale: scale) {
                button(.snooze, scale: scale) {
                    HStack(spacing: 6 * scale) {
                        Image(systemName: "zzz").font(.system(size: 11 * scale, weight: .bold))
                        // Outside working hours, a snoozed break waits for them, however long that is.
                        Text(verbatim: timedSnooze ?? snooze)
                    }
                    .padding(.horizontal, 13 * scale)
                }
                // The arrow's menu is for another length than the button's own, so it needs one to offer.
                if buttons.hasSnoozeChoice {
                    capsuleDivider(scale: scale)
                    button(.snoozeFor, scale: scale) {
                        Image(systemName: "chevron.down").font(.system(size: 10 * scale, weight: .bold))
                            .padding(.leading, 8 * scale)
                            .padding(.trailing, 10 * scale)
                    }
                    .help(String(bradipo: "Snooze for another length"))
                }
            }
            // Expose the controls even with the pointer away, when the phrase is visible in their place.
            .accessibilityRepresentation {
                Button(spokenSnooze) { act(.snooze(for: nil)) }
                    .accessibilityInputLabels([timedSnooze, snooze, spokenSnooze].compactMap { $0 }.map(Text.init(verbatim:)))
                    .accessibilityActions {
                        ForEach(buttons.otherSnoozeLengths, id: \.self) { length in
                            Button(snoozeDescription(length)) {
                                act(.snooze(for: length))
                            }
                        }
                    }
            }
            .accessibilityHidden(!buttons.canSnooze)
            button(.stop, scale: scale) { Text(verbatim: stop).padding(.horizontal, 13 * scale) }
                .clipShape(Capsule())
                .overlay { Capsule().strokeBorder(cream.opacity(increasesContrast ? 1 : 0.26), lineWidth: scale) }
                .opacity(pointer.state.isOver ? 1 : 0)
                .accessibilityRepresentation {
                    Button(end) { act(.stop) }
                        .accessibilityInputLabels([Text(verbatim: stop), Text(verbatim: end)])
                }
            // After Stop, as the parts of one capsule like Snooze and its arrow: − and +, then restart, which sets the
            // countdown too, back to the break's full length. As in the menu, the capsule is beside the time it sets,
            // so any room the buttons don't need, such as in a long phrase's place, goes between Stop and it.
            capsule(scale: scale) {
                minuteButton(.removeMinute, scale: scale)
                capsuleDivider(scale: scale)
                minuteButton(.addMinute, scale: scale)
                capsuleDivider(scale: scale)
                button(.restart, scale: scale) { capsuleSymbol(restartArrow, scale: scale) }
                    .help(restart)
            }
            // Like Snooze and Stop, they're there for VoiceOver with the pointer away too. They're laid out as they're
            // drawn, so that VoiceOver outlines each where it is.
            .accessibilityRepresentation {
                HStack(spacing: scale) {
                    spokenMinuteButton(.removeMinute, scale: scale)
                    spokenMinuteButton(.addMinute, scale: scale)
                    spokenCapsuleButton(restart, symbol: restartArrow, scale: scale) { act(.restart) }
                }
            }
            // Laid out after Snooze and Stop, the frame takes only the room they leave, so their text doesn't shrink to
            // share it, and it doesn't widen the banner. A spacer would, as the stack puts its spacing on both sides.
            .frame(maxWidth: .infinity, alignment: .trailing)
            .layoutPriority(-1)
        }
        .font(.system(size: 13 * scale, weight: .semibold, design: .rounded))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    /// Buttons that are the parts of one control, on the capsule they share. Like every button, it shows once the
    /// pointer has moved onto the banner.
    private func capsule(scale: CGFloat, @ViewBuilder parts: () -> some View) -> some View {
        HStack(spacing: 0, content: parts)
            .background(cream.opacity(0.11))
            .clipShape(Capsule())
            // With Increase Contrast, the edges are solid cream, as faint ones don't stand out from the banner.
            .overlay { if increasesContrast { Capsule().strokeBorder(cream, lineWidth: scale) } }
            .opacity(pointer.state.isOver ? 1 : 0)
    }

    /// The hairline between two parts of a capsule.
    private func capsuleDivider(scale: CGFloat) -> some View {
        Rectangle().fill(cream.opacity(increasesContrast ? 1 : 0.17))
            .frame(width: scale, height: 34 * scale)
    }

    /// The button that takes a minute from the break, or the one that adds a minute to it. It's dimmed while the timer
    /// won't move the countdown its way, such as with a minute or less left to take from.
    @ViewBuilder
    private func minuteButton(_ button: BreakCardPointer.Button, scale: CGFloat) -> some View {
        if let step = button.countdownStep {
            self.button(button, scale: scale, isEnabled: countdown.buttons.minuteButtonEnabled(button)) {
                capsuleSymbol(minuteSymbol(step), scale: scale)
            }
            .help(minuteTitle(step))
        }
    }

    /// A minute button as VoiceOver reads and presses it.
    @ViewBuilder
    private func spokenMinuteButton(_ button: BreakCardPointer.Button, scale: CGFloat) -> some View {
        if let step = button.countdownStep {
            spokenCapsuleButton(minuteTitle(step), symbol: minuteSymbol(step),
                                isEnabled: countdown.buttons.minuteButtonEnabled(button), scale: scale) {
                act(.moveCountdown(by: step))
            }
        }
    }

    /// A button of the capsule with − and + as VoiceOver reads and presses it, as large as it's drawn.
    private func spokenCapsuleButton(_ title: String, symbol: String, isEnabled: Bool = true, scale: CGFloat,
                                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            capsuleSymbol(symbol, scale: scale)
                .frame(height: 34 * scale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .disabled(!isEnabled)
    }

    /// The symbol on a button of the capsule with − and +, as wide as the button. The three are the same size, so that
    /// they look even.
    private func capsuleSymbol(_ systemName: String, scale: CGFloat) -> some View {
        Image(systemName: systemName).font(.system(size: 11 * scale, weight: .bold))
            .padding(.horizontal, 11 * scale)
    }

    /// The minus or the plus, for the button that moves the countdown by `step`.
    private func minuteSymbol(_ step: TimeInterval) -> String {
        step > 0 ? "plus" : "minus"
    }

    private func minuteTitle(_ step: TimeInterval) -> String {
        step > 0 ? String(bradipo: "Add a minute") : String(bradipo: "Remove a minute")
    }

    private func snoozeDescription(_ length: TimeInterval) -> String {
        String(bradipo: "Snooze for \(BreakTimer.spoken(seconds: Int(length)))")
    }

    /// Increase Contrast adds solid edges around the controls and between the snooze choices.
    private var increasesContrast: Bool { contrast == .increased }

    /// Draws a button and says where it is. The banner's view takes every click, so that a press can also move the
    /// banner, and finds the button at one by these frames.
    ///
    /// The button at the pointer turns cream with a dark label, and dims a little while pressed. Keeping the label
    /// cream would make it hard to read as the button lights up. A button that isn't enabled has a faint label and
    /// doesn't light up.
    private func button(_ button: BreakCardPointer.Button, scale: CGFloat, isEnabled: Bool = true,
                        @ViewBuilder label: () -> some View) -> some View {
        let highlight: Double = if !isEnabled {
            0
        } else if pointer.state.pressed == button {
            0.8
        } else if pointer.state.hovered == button {
            1
        } else {
            0
        }
        return label()
            .frame(height: 34 * scale)
            .foregroundStyle(highlight > 0 ? accent.background : cream.opacity(isEnabled ? 1 : 0.35))
            .background(cream.opacity(highlight), in: Rectangle())
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: {
                pointer.frames[button] = $0
            }
            .onDisappear { pointer.frames[button] = nil }
    }
}

/// Only the digits and the tide need to follow every tick.
private struct BannerTime: View {
    let countdown: BreakCountdown
    let scale: CGFloat
    let color: Color

    var body: some View {
        ZStack(alignment: .trailing) {
            Text(verbatim: "00:00").hidden()
            Text(verbatim: countdown.timer.formattedBreakTime)
        }
        .font(.system(size: 14 * scale, weight: .medium, design: .monospaced))
        .foregroundStyle(color)
        .fixedSize()
        .accessibilityRepresentation { Text(verbatim: spokenValue) }
        // VoiceOver reads what the break is about, and how long it has left, before the buttons drawn ahead of it.
        .accessibilitySortPriority(1)
    }

    /// The group names the break, so it only needs to read a phrase that says something else.
    private var spokenValue: String {
        let remaining = countdown.timer.spokenRemainingTime()
        return countdown.phrase == countdown.timer.breakKind.title() ? remaining : "\(countdown.phrase), \(remaining)"
    }
}

/// A lighter shade over as much of the banner as is left of the break, from the left, so the banner drains as the break
/// runs.
///
/// Core Animation moves its edge, outside the app, so the app sleeps while the edge moves. Each time the countdown is
/// updated, about once a second, the tide works out how much of the break is left by now and hands Core Animation a
/// move of the edge from there to the banner's left, for as long as the break has left. So it's right at once on a
/// banner that's resized and for a break that starts over or gets longer or shorter, and it runs on when a tick comes
/// late. With Reduce Motion, the edge only moves as the countdown is updated, and steps along with it.
///
/// Redrawing the tide in SwiftUI instead, even only as often as its edge moved a pixel, woke the app for every frame of
/// each display with a banner whenever the next drawing was less than about a quarter of a second away. That's the case
/// for a 2-minute break on a banner 446 points wide on a Retina display, whose edge moves a pixel every 0.13 s.
private struct Tide: NSViewRepresentable {
    let countdown: BreakCountdown
    let tint: Color

    func makeNSView(context: Context) -> TideView {
        TideView()
    }

    /// SwiftUI calls this again as the countdown's timer changes, since it's read here, and as the environment changes.
    /// A moving tide is worked out from the timer at that moment either way, so a change of appearance doesn't send its
    /// edge back to where it was at the last update.
    func updateNSView(_ view: TideView, context: Context) {
        view.show(timer: countdown.timer, moving: !context.environment.accessibilityReduceMotion,
                  scale: context.environment.displayScale, tint: tint.resolve(in: context.environment).cgColor)
    }
}

/// Draws the tide's shade on a layer of its own, whose edge Core Animation can move without the app.
///
/// The shade is as wide as the banner, and its anchor point is on the banner's left edge. The anchor point's x is how
/// much of the shade has gone past that edge, as a fraction of its width, so a move of it keeps its place across a
/// banner that's resized.
private final class TideView: NSView {
    private let shade = CAGradientLayer()
    private var timer: BreakTimer?
    /// Whether the edge moves between updates, which it doesn't with Reduce Motion.
    private var moving = false
    /// Pixels per point on the banner's display, for how often the edge is drawn.
    private var scale: CGFloat = 1

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        shade.startPoint = CGPoint(x: 0, y: 0.5)
        shade.endPoint = CGPoint(x: 1, y: 0.5)
        layer?.addSublayer(shade)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(timer: BreakTimer, moving: Bool, scale: CGFloat, tint: CGColor) {
        self.timer = timer
        self.moving = moving
        self.scale = scale
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shade.colors = [tint, tint, tint.copy(alpha: 0) ?? tint]
        CATransaction.commit()
        drain()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shade.bounds = CGRect(origin: .zero, size: bounds.size)
        shade.position = CGPoint(x: 0, y: bounds.height / 2)
        // The tide ends in a soft edge, 22 points wide on a banner of its natural height.
        let edge = min(1, 22 * bounds.height / 58 / max(bounds.width, 1))
        shade.locations = [0, NSNumber(value: 1 - edge), 1]
        CATransaction.commit()
        // The edge moves faster across a wider banner, so it's drawn more often.
        drain()
    }

    /// Covers as much of the banner as is left of the break, and moves the edge to the banner's left for as long as the
    /// break has left, unless it stands still.
    private func drain() {
        guard let timer else { return }
        let now = BreakTimer.now
        // With Reduce Motion, the edge stays where the last tick put it until the next, as the countdown does, also
        // when the banner is resized or changes appearance in between.
        let left = moving ? timer.fractionOfBreakLeft(at: now) : timer.fractionOfBreakLeftAtLastTick
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if moving, let time = timer.timeUntilTideDrains(at: now), time > 0,
           let interval = timer.tideRedrawInterval(bannerWidthInPixels: bounds.width * scale) {
            shade.anchorPoint.x = 1
            let move = CABasicAnimation(keyPath: "anchorPoint.x")
            move.fromValue = 1 - left
            move.toValue = 1
            move.duration = time
            move.beginTime = shade.convertTime(CACurrentMediaTime(), from: nil)
            // About a frame for each pixel the edge moves, as often as the app used to draw it, so the edge still moves
            // about a pixel at a time, and a long break asks for fewer frames than a short one.
            let rate = Float(1 / interval)
            move.preferredFrameRateRange = CAFrameRateRange(minimum: rate, maximum: rate, preferred: rate)
            // It takes the place of the last move.
            shade.add(move, forKey: "drain")
        } else {
            shade.removeAnimation(forKey: "drain")
            shade.anchorPoint.x = 1 - left
        }
        CATransaction.commit()
    }
}

/// Offers its view no more than a width, also when the view is asked for the size it would like best. Text
/// that's asked for that measures itself as one line, however long. A phrase would then get the width of its
/// two lines with the height of one, which is room for one line only.
private struct WidthLimit: Layout {
    let width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(limited(proposal)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: limited(proposal))
    }

    private func limited(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(width: min(proposal.width ?? width, width), height: proposal.height)
    }
}

/// Lays its view out as wide as the view would like to be, but no narrower than `minimum` and no wider than it's
/// offered.
private struct PreferredWidth: Layout {
    let minimum: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let view = subviews.first else { return .zero }
        // Offered no more than its minimum, the view takes all it's offered, however wide it would like to be. That
        // spares measuring it again at each tick of the countdown, as in a banner that isn't stretched.
        if let width = proposal.width, width <= minimum { return view.sizeThatFits(proposal) }
        let ideal = max(minimum, view.sizeThatFits(.unspecified).width)
        return view.sizeThatFits(ProposedViewSize(width: min(ideal, proposal.width ?? ideal), height: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
