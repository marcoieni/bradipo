import AppKit
import BradipoCore
import Testing
@testable import bradipo

/// The calls of the app's handlers for a banner's buttons, in the order the overlay makes them.
@MainActor private final class HandlerCalls {
    enum Call: Equatable {
        case stop
        case snooze(TimeInterval?)
        case moveCountdown(TimeInterval)
        case restart
    }

    var calls: [Call] = []
}

/// A short break that has just started.
private func aBreak() -> BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(.short, at: 0, activity: .active)
    return timer
}

/// A real overlay, whose buttons the tests press as a banner's own would be, through the actions and the menu of
/// snooze lengths that a banner of the break or the preview on screen has.
@MainActor final class BreakBannerActionTests {
    private let handlers = HandlerCalls()
    private let overlay: BreakOverlay
    private let defaults: UserDefaults
    private let suite: String

    /// The overlay reads its settings from a set of defaults of its own, with the banner and the glow turned off, so
    /// that a test doesn't flash a break over the Mac it runs on. Registering the settings' defaults, as other tests
    /// do, registers them for every set of defaults in the process, the banner turned on among them, so the overlay
    /// can't read the standard ones.
    init() throws {
        (defaults, suite) = try registeredDefaults()
        defaults.set(false, forKey: DefaultsKey.showBreakBanner)
        defaults.set(0.0, forKey: DefaultsKey.borderGlowIntensity)
        // A preview's −, + and restart announce its new time through NSApp, which is nil until something asks for the
        // shared application. Without it, a press that reached a preview that has gone would crash the test run
        // rather than fail its test.
        _ = NSApplication.shared
        let handlers = handlers
        overlay = BreakOverlay(defaults: defaults,
                               onEndBreak: { handlers.calls.append(.stop) },
                               onSnoozeBreak: { handlers.calls.append(.snooze($0)) },
                               onMoveCountdown: { handlers.calls.append(.moveCountdown($0)) },
                               onRestart: { handlers.calls.append(.restart) })
    }

    isolated deinit { defaults.removePersistentDomain(forName: suite) }

    /// Each of the buttons of the banner of the break on screen goes to the app's timer, which runs the break.
    @Test func theBreaksOwnBannerAsksTheAppsTimer() throws {
        overlay.show(timer: aBreak())
        let banner = try #require(overlay.bannerActions)

        banner(.moveCountdown(by: -60))
        banner(.moveCountdown(by: 60))
        banner(.restart)
        banner(.snooze(for: 300))
        banner(.stop)

        #expect(handlers.calls == [.moveCountdown(-60), .moveCountdown(60), .restart, .snooze(300), .stop])
    }

    /// The preview's own Stop ends the preview, and leaves the app's timer alone, which doesn't know of it.
    @Test func thePreviewsOwnBannerEndsThePreview() throws {
        overlay.startBreakPreview()
        let preview = try #require(overlay.bannerActions)

        preview(.stop)

        #expect(overlay.breakScreen.showing == nil)
        #expect(handlers.calls.isEmpty)
    }

    /// VoiceOver might still press a banner that has gone. With no break on screen, the buttons of a preview that has
    /// ended would otherwise have gone to the app's timer: − and + would move the work interval's countdown.
    @Test func theBannerOfAnEndedPreviewLeavesTheWorkIntervalAlone() throws {
        overlay.startBreakPreview()
        let preview = try #require(overlay.bannerActions)
        overlay.endBreakPreview()

        preview(.moveCountdown(by: -60))
        preview(.moveCountdown(by: 60))
        preview(.restart)
        preview(.snooze(for: nil))
        preview(.stop)

        #expect(overlay.breakScreen.showing == nil)
        #expect(handlers.calls.isEmpty)
    }

    /// A break that comes due takes the screen over from a preview, and its banner takes the place of the preview's.
    /// The preview's buttons, pressed then, would otherwise have moved, snoozed or stopped the break.
    @Test func theBannerOfAPreviewLeavesTheBreakThatTookItsPlaceAlone() throws {
        overlay.startBreakPreview()
        let preview = try #require(overlay.bannerActions)
        overlay.show(timer: aBreak())

        preview(.moveCountdown(by: -60))
        preview(.moveCountdown(by: 60))
        preview(.restart)
        preview(.snooze(for: nil))
        preview(.stop)

        #expect(overlay.breakScreen.showing == .break)
        #expect(handlers.calls.isEmpty)
    }

    /// The banner of a break that has ended, pressed during the next one, would otherwise have moved, snoozed or
    /// stopped that break.
    @Test func theBannerOfAnEndedBreakLeavesTheNextBreakAlone() throws {
        overlay.show(timer: aBreak())
        let endedBreak = try #require(overlay.bannerActions)
        overlay.hide()
        overlay.show(timer: aBreak())

        endedBreak(.moveCountdown(by: -60))
        endedBreak(.moveCountdown(by: 60))
        endedBreak(.restart)
        endedBreak(.snooze(for: nil))
        endedBreak(.stop)

        #expect(handlers.calls.isEmpty)
    }

    /// A length chosen from the menu of a banner's snooze arrow snoozes that banner's break for it. The menu can still
    /// be open as the break ends and the next one starts, and then the length leaves the next break alone.
    @Test func aSnoozeLengthGoesToTheBreakOfItsBanner() throws {
        overlay.show(timer: aBreak())
        let menu = try #require(overlay.snoozeLengthsMenu)
        let index = try #require(menu.items.firstIndex { $0.action != nil })
        let length = TimeInterval(menu.items[index].tag)

        menu.performActionForItem(at: index)
        #expect(handlers.calls == [.snooze(length)])

        overlay.hide()
        overlay.show(timer: aBreak())
        menu.performActionForItem(at: index)
        #expect(handlers.calls == [.snooze(length)])
    }
}
