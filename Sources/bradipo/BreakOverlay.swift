import AppKit
import BradipoCore
import ColorSync
import Observation
import SwiftUI

@MainActor
final class BreakOverlay: NSObject {
    private var glows: [ReminderPanel] = []
    private var banners: [ReminderPanel] = []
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
    private var showsBanner: Bool { defaults.bool(forKey: DefaultsKey.showBreakBanner) }
    /// Off until turned on, so people watching a screen share or recording don't see the glow or the banner.
    private var sharingType: NSWindow.SharingType {
        defaults.bool(forKey: DefaultsKey.showBreaksInScreenSharing) ? .readOnly : .none
    }
    let intensity: BorderGlowIntensity
    /// Whether a break or a preview of one is on screen, which the row in Settings that previews a break follows.
    let breakScreen = BreakScreen()
    /// The break on screen, or the preview of one. It's set only as one starts or ends: a tick changes its timer.
    private var countdown: BreakCountdown? {
        didSet { breakScreen.showing = countdown.map { $0.isPreview ? .preview : .break } }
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
    private var accentObservation: NSKeyValueObservation?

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
            selector: #selector(restyle),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil
        )
        accentObservation = UserDefaults.standard.observe(\.accentColor) { [weak self] _, _ in
            // KVO reports a change on the thread that made it, which needn't be the main one.
            Task { @MainActor in self?.restyle() }
        }
    }

    /// Draws the glow and the banners on screen as set by now: the accent color, the glow's intensity, and macOS's
    /// contrast and motion.
    @objc private func restyle() {
        for panel in glows { (panel.contentView as? GlowView)?.restyle() }
        for panel in banners { (panel.contentView as? CardHostingView)?.rootView.restyle() }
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
        // A preview can always be ended.
        timer.strictBreaks = false
        // Nothing holds it, as a pause, a meeting, an app, time away or working hours would hold a break.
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
        intensity.value = BorderGlowIntensity.savedValue(in: defaults)
        if let countdown, countdown.isPreview {
            var timer = countdown.timer
            timer.configure(savedIn: defaults, at: BreakTimer.now)
            // Then ticked up to now, as the app's timer is. With the banner turned on or off, the preview ticks with
            // each second or only as it runs out.
            runPreview(countdown, on: timer)
        }
        updatePanels()
        restyle()
        for panel in glows + banners { panel.sharingType = sharingType }
    }

    func setGlowIntensity(_ value: Double) {
        guard value != intensity.value else { return }
        let wasOff = intensity.value == 0
        intensity.value = value
        defaults.set(value, forKey: DefaultsKey.borderGlowIntensity)
        if wasOff || value == 0 { updatePanels() }
        for panel in glows { (panel.contentView as? GlowView)?.restyle() }
        // The slider tracks the mouse in a nested run loop. Flush the layer updates before the next drag event.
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
        dismiss(&banners)
    }

    private func dismiss(_ panels: inout [ReminderPanel]) {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    private func updatePanels(animated: Bool = false) {
        var added: [ReminderPanel] = []
        if intensity.value == 0 || (countdown == nil && !isPreviewingGlow) {
            dismiss(&glows)
        } else if glows.isEmpty {
            glows = NSScreen.screens.map { screen in
                ReminderPanel(content: GlowView(intensity: intensity), frame: screen.frame, receivesClicks: false)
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
                context.duration = 0.55
                added.forEach { $0.animator().alphaValue = 1 }
            } completionHandler: { [weak self] in
                Task { @MainActor in self?.refreshBannerCursor() }
            }
        } else {
            refreshBannerCursor()
        }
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
        card.toolTip = String(bradipo: "Drag an edge or corner to resize. Drag the center to move.")
        let size = card.rootView.parts.card
        let placement = BreakCardPlacement(displayID: screen.bannerDisplayID, visibleFrame: screen.visibleFrame,
                                           cardSize: size, defaults: defaults)
        card.placement = placement
        return ReminderPanel(content: card, frame: placement.savedFrame, receivesClicks: true)
    }

    /// The card of a banner that shows `countdown`. What VoiceOver presses goes where a click does, to the break or to
    /// the preview it shows.
    private func makeCard(for countdown: BreakCountdown) -> CardHostingView {
        let card = CardHostingView(rootView: BreakCard(countdown: countdown, act: actions(for: countdown)))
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

private extension UserDefaults {
    /// Named as its key, `DefaultsKey.accentColor`, to be observed.
    @objc dynamic var accentColor: Int { integer(forKey: DefaultsKey.accentColor) }
}

private extension NSScreen {
    var bannerDisplayID: String {
        displayID.flatMap { CGDisplayCreateUUIDFromDisplayID($0) }
            .map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String } ?? localizedName
    }
}

/// A panel of the glow, a banner or a break's warning, which floats over every app and never takes the keyboard.
final class ReminderPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func orderOut(_ sender: Any?) {
        let card = contentView as? CardHostingView
        card?.endDrag()
        card?.releaseCursor()
        super.orderOut(sender)
    }

    init(content: NSView, frame: NSRect, receivesClicks: Bool) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = receivesClicks
        hidesOnDeactivate = false
        ignoresMouseEvents = !receivesClicks
        acceptsMouseMovedEvents = receivesClicks
        // While an alert or a file chooser waits for an answer, AppKit drops the clicks on bradipo's other windows.
        // The banner takes them anyway, so that its buttons work and it can be dragged then too.
        worksWhenModal = receivesClicks
        if receivesClicks {
            setAccessibilityLabel(String(bradipo: "Break reminder"))
        } else {
            setAccessibilityElement(false)
        }
        animationBehavior = .none
        level = .floating
        collectionBehavior = [
            .canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary,
            .stationary, .ignoresCycle,
        ]
        contentView = content
        setFrame(frame, display: true)
    }
}

private final class CardHostingView: NSView {
    private typealias ResizeHandle = BreakCardPlacement.ResizeHandle
    private struct Grab {
        let pointer: NSPoint
        let frame: NSRect
        let handle: ResizeHandle?
    }

    let rootView: BreakCard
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

    init(rootView: BreakCard) {
        self.rootView = rootView
        super.init(frame: rootView.frame)
        wantsLayer = true
        // Give the window server a hit target even at the transparent-looking corners.
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.01).cgColor
        rootView.autoresizingMask = [.width, .height]
        addSubview(rootView)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // Route every click on the banner, buttons, label and resize border alike, to this view. A press on a button can
    // then still turn into a drag that moves the banner.
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }

    /// What VoiceOver finds at the pointer. AppKit would look for it with `hitTest`, and find this view.
    override func accessibilityHitTest(_ point: NSPoint) -> Any? {
        // AppKit asks on the main thread, without saying so in the method's declaration.
        MainActor.assumeIsolated { rootView.element(onScreenAt: point) }
    }

    /// A point of this view as the card measures it, which is from its top-left corner.
    private func cardPoint(_ point: NSPoint) -> CGPoint {
        isFlipped ? point : CGPoint(x: point.x, y: bounds.height - point.y)
    }

    /// Where the snooze button is on screen, with its arrow, for the menu that opens along it.
    var snoozeButtonOnScreen: NSRect? {
        let frames = rootView.buttons.frames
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
        var pointer = rootView.pointer
        let result = change(&pointer, rootView.buttons.frames)
        if pointer != rootView.pointer { rootView.pointer = pointer }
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
        // The break panel never becomes key, even when the pointer is over it.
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
        } else if rootView.pointer.isOver,
                  BreakCardPointer.button(at: cardPoint(local), in: rootView.buttons.frames) != nil {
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
            // A press can come with no move before it, as from a touch screen or by remote control. Where the buttons
            // always show, it's meant for the one it's on, unless the pointer is still where the banner came up.
            if rootView.showsPhraseAndButtons(in: bounds.size) {
                state.moved(to: cardPoint(local), onScreen: window.convertPoint(toScreen: point), over: frames)
            }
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

/// What the banner's buttons show, including the choices they offer VoiceOver. Observed separately from the time
/// so that a tick only redraws the buttons when one changes, such as when a minute can no longer be taken away.
struct BannerButtons: Equatable {
    let breakKind: BreakKind
    let snoozeLength: TimeInterval?
    let otherSnoozeLengths: [TimeInterval]
    var hasSnoozeChoice: Bool { !otherSnoozeLengths.isEmpty }
    /// Whether the banner has its Snooze and Stop buttons. It has neither during a strict break.
    let canStopBreak: Bool
    private let canRemoveMinute: Bool
    private let canAddMinute: Bool

    init(_ timer: BreakTimer) {
        breakKind = timer.breakKind
        snoozeLength = timer.snoozeLength
        otherSnoozeLengths = timer.otherSnoozeLengths
        canStopBreak = timer.canStopBreak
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

/// A line along the edge of the display, blurred. It's the shadow of a layer that draws nothing itself, so the window
/// server draws it, without a picture as large as the display.
private final class GlowView: NSView {
    private let intensity: BorderGlowIntensity
    /// A layer of its own, as AppKit sets the shadow of a view's.
    private let glow = CALayer()

    init(intensity: BorderGlowIntensity) {
        self.intensity = intensity
        super.init(frame: .zero)
        wantsLayer = true
        glow.shadowOffset = .zero
        layer?.addSublayer(glow)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        restyle()
    }

    /// Draws the glow in the accent color, and as intense, as set by now.
    func restyle() {
        let edge = RoundedRectangle(cornerRadius: 18, style: .continuous).path(in: bounds).cgPath
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        glow.shadowPath = edge.copy(strokingWithWidth: intensity.lineWidth, lineCap: .butt, lineJoin: .miter,
                                    miterLimit: 10)
        glow.shadowRadius = intensity.blurRadius
        glow.shadowOpacity = Float(intensity.opacity)
        glow.shadowColor = BreakAccent.saved.color.cgColor
        CATransaction.commit()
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
/// Redrawing the tide in the app instead, even only as often as its edge moved a pixel, would wake the app for every
/// frame: every 0.13 s for a 2-minute break on a banner 446 points wide on a Retina display.
///
/// The shade is as wide as the banner, and its anchor point is on the banner's left edge. The anchor point's x is how
/// much of the shade has gone past that edge, as a fraction of its width, so a move of it keeps its place across a
/// banner that's resized.
final class TideView: NSView {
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
        // It drains towards the right in a right-to-left interface, as the banner's other contents are mirrored.
        let isRightToLeft = userInterfaceLayoutDirection == .rightToLeft
        shade.position = CGPoint(x: isRightToLeft ? bounds.width : 0, y: bounds.height / 2)
        shade.transform = CATransform3DMakeScale(isRightToLeft ? -1 : 1, 1, 1)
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
