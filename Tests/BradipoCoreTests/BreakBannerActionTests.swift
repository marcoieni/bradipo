import AppKit
import BradipoCore
import Testing
@testable import bradipo

/// What the overlay asks of the app's timer, in the order it asks, as the app's handlers for a banner's buttons would
/// get it.
@MainActor private final class AppTimer {
    enum Request: Equatable {
        case stop
        case snooze(TimeInterval?)
        case moveCountdown(TimeInterval)
        case restart
    }

    var requests: [Request] = []
}

/// An overlay that asks `app` what a break's banner asks of the app's timer. It puts nothing on screen, so that a test
/// doesn't flash a break over the Mac it runs on: its glow is turned off, and the tests' own defaults don't have the
/// banner on.
@MainActor private func overlay(asking app: AppTimer) -> BreakOverlay {
    // A preview's −, + and restart announce its new time through the app.
    _ = NSApplication.shared
    let overlay = BreakOverlay(onEndBreak: { app.requests.append(.stop) },
                               onSnoozeBreak: { app.requests.append(.snooze($0)) },
                               onMoveCountdown: { app.requests.append(.moveCountdown($0)) },
                               onRestart: { app.requests.append(.restart) })
    overlay.intensity.value = 0
    return overlay
}

/// A short break that has just started.
private func aBreak() -> BreakTimer {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: 20, now: 0)
    timer.startBreak(.short, at: 0, activity: .active)
    return timer
}

/// Each of the banner's buttons of the break on screen goes to the app's timer, which runs the break.
@MainActor @Test func theBreaksOwnBannerAsksTheAppsTimer() throws {
    let app = AppTimer()
    let overlay = overlay(asking: app)
    overlay.show(timer: aBreak())
    let breakOnScreen = try #require(overlay.countdown)

    overlay.perform(.moveCountdown(by: -60), from: breakOnScreen)
    overlay.perform(.moveCountdown(by: 60), from: breakOnScreen)
    overlay.perform(.restart, from: breakOnScreen)
    overlay.perform(.snooze(for: 300), from: breakOnScreen)
    overlay.perform(.stop, from: breakOnScreen)

    #expect(app.requests == [.moveCountdown(-60), .moveCountdown(60), .restart, .snooze(300), .stop])
}

/// The preview's own Stop ends the preview, and leaves the app's timer alone, which doesn't know of it.
@MainActor @Test func thePreviewsOwnBannerEndsThePreview() throws {
    let app = AppTimer()
    let overlay = overlay(asking: app)
    overlay.startBreakPreview()
    let preview = try #require(overlay.countdown)

    overlay.perform(.stop, from: preview)

    #expect(overlay.countdown == nil)
    #expect(app.requests.isEmpty)
}

/// VoiceOver can still press a banner that has gone. With no break on screen, the buttons of a preview that has ended
/// would otherwise have gone to the app's timer: + would add a minute to the work interval, and Stop would end it.
@MainActor @Test func theBannerOfAnEndedPreviewLeavesTheWorkIntervalAlone() throws {
    let app = AppTimer()
    let overlay = overlay(asking: app)
    overlay.startBreakPreview()
    let preview = try #require(overlay.countdown)
    overlay.endBreakPreview()

    overlay.perform(.moveCountdown(by: -60), from: preview)
    overlay.perform(.moveCountdown(by: 60), from: preview)
    overlay.perform(.restart, from: preview)
    overlay.perform(.snooze(for: nil), from: preview)
    overlay.perform(.stop, from: preview)

    #expect(app.requests.isEmpty)
}

/// A break that comes due takes the screen over from a preview, and its banner takes the place of the preview's. The
/// preview's Stop, pressed then, would otherwise have stopped the break.
@MainActor @Test func theBannerOfAPreviewDoesntStopTheBreakThatTookItsPlace() throws {
    let app = AppTimer()
    let overlay = overlay(asking: app)
    overlay.startBreakPreview()
    let preview = try #require(overlay.countdown)
    overlay.show(timer: aBreak())

    overlay.perform(.stop, from: preview)

    #expect(app.requests.isEmpty)
}

/// The banner of a break that has ended, pressed during the next one, would otherwise have moved or ended that break.
@MainActor @Test func theBannerOfAnEndedBreakLeavesTheNextBreakAlone() throws {
    let app = AppTimer()
    let overlay = overlay(asking: app)
    overlay.show(timer: aBreak())
    let endedBreak = try #require(overlay.countdown)
    overlay.hide()
    overlay.show(timer: aBreak())

    overlay.perform(.moveCountdown(by: 60), from: endedBreak)
    overlay.perform(.snooze(for: nil), from: endedBreak)
    overlay.perform(.stop, from: endedBreak)

    #expect(app.requests.isEmpty)
}
