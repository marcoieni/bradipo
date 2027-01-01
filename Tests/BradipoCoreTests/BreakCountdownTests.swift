import BradipoCore
import Observation
import Testing
@testable import bradipo

@MainActor private final class ButtonObservation {
    private(set) var changed = false

    init(_ countdown: BreakCountdown) {
        withObservationTracking {
            _ = countdown.buttons
        } onChange: {
            MainActor.assumeIsolated { self.changed = true }
        }
    }
}

@MainActor @Test func bannerButtonsRefreshAtOneMinuteButNotEverySecond() {
    var timer = BreakTimer(workDuration: 1200, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    let countdown = BreakCountdown(timer: timer, phrase: "", isPreview: false)
    let observation = ButtonObservation(countdown)

    timer.tick(at: 59, activity: .active)
    countdown.timer = timer
    #expect(countdown.timer.formattedBreakTime == "1:01")
    #expect(!observation.changed)
    #expect(countdown.buttons.minuteButtonEnabled(.removeMinute))

    timer.tick(at: 60, activity: .active)
    countdown.timer = timer
    #expect(observation.changed)
    #expect(!countdown.buttons.minuteButtonEnabled(.removeMinute))
    #expect(countdown.buttons.minuteButtonEnabled(.addMinute))

    timer.restart(at: 60)
    countdown.timer = timer
    #expect(countdown.buttons.minuteButtonEnabled(.removeMinute))
}

@MainActor @Test func addingAMinuteAtTheLimitDisablesThePlusButton() {
    var timer = BreakTimer(workDuration: 1200, breakDuration: 98 * 60 + 59, now: 0)
    timer.startBreak(at: 0, activity: .active)
    let countdown = BreakCountdown(timer: timer, phrase: "", isPreview: false)
    #expect(countdown.buttons.minuteButtonEnabled(.addMinute))

    timer.moveCountdown(by: 60, at: 1)
    countdown.timer = timer
    #expect(!countdown.buttons.minuteButtonEnabled(.addMinute))
    #expect(countdown.buttons.minuteButtonEnabled(.removeMinute))
}

@MainActor @Test func bannerFollowsChangesToVoiceOverSnoozeChoicesEvenWhenTheArrowStays() {
    var timer = BreakTimer(workDuration: 600, breakDuration: 120, now: 0)
    timer.startBreak(at: 0, activity: .active)
    let countdown = BreakCountdown(timer: timer, phrase: "", isPreview: true)
    let observation = ButtonObservation(countdown)
    #expect(countdown.buttons.otherSnoozeLengths == [20, 60, 300, 600])

    timer.configure(workDuration: 300, breakDuration: 120, at: 1)
    countdown.timer = timer
    #expect(observation.changed)
    #expect(countdown.buttons.otherSnoozeLengths == [20, 60, 300])
}

@MainActor @Test func duringAStrictBreakTheBannerOnlyOffersToMakeItLonger() {
    var timer = BreakTimer(workDuration: 1200, breakDuration: 120, now: 0)
    timer.strictBreaks = true
    timer.startBreak(at: 0, activity: .active)
    let countdown = BreakCountdown(timer: timer, phrase: "", isPreview: false)
    let buttons = countdown.buttons
    #expect(!buttons.canStopBreak)
    // VoiceOver's actions of the snooze button are these lengths.
    #expect(buttons.otherSnoozeLengths.isEmpty)
    #expect(!buttons.minuteButtonEnabled(.removeMinute))
    #expect(buttons.minuteButtonEnabled(.addMinute))

    // A minute that was added can be taken back.
    timer.moveCountdown(by: 60, at: 0)
    countdown.timer = timer
    #expect(countdown.buttons.minuteButtonEnabled(.removeMinute))
}
