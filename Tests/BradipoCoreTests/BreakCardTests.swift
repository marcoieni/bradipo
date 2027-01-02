import AppKit
import BradipoCore
import Testing
@testable import bradipo

private let longPhrase = "Look out of the window at something far away, and let your eyes rest until the time is up"

/// The countdown of a break that has just started.
@MainActor private func countdown(breakDuration: TimeInterval = 120, isStrict: Bool = false,
                                  phrase: String = "Rest") -> BreakCountdown {
    var timer = BreakTimer(workDuration: 20 * 60, breakDuration: breakDuration, now: 0)
    timer.strictBreaks = isStrict
    timer.startBreak(.short, at: 0, activity: .active)
    return BreakCountdown(timer: timer, phrase: phrase, isPreview: false)
}

@MainActor private func card(_ countdown: BreakCountdown, widened: CGFloat = 1,
                             act: @escaping (BreakOverlay.BannerAction) -> Void = { _ in }) -> BreakCard {
    _ = NSApplication.shared
    let card = BreakCard(countdown: countdown, act: act)
    card.setFrameSize(CGSize(width: card.parts.card.width * widened, height: card.parts.card.height))
    card.layoutSubtreeIfNeeded()
    return card
}

/// Returns once the card has followed the changes made so far, which it does in the main queue.
@MainActor private func cardFollowsChanges() async {
    await withCheckedContinuation { followed in DispatchQueue.main.async { followed.resume() } }
}

// MARK: - Text

@MainActor @Test func aTextShrinksNoMoreThanItNeeds() {
    let text = BannerText("Snooze 2 min", font: .rounded(13))
    let width = NSAttributedString(string: text.string, attributes: [.font: text.font]).size().width
    func size(in width: CGFloat) -> CGFloat {
        var text = text
        text.shrink(to: width)
        return text.font.pointSize
    }
    #expect(size(in: width) == 13)
    #expect(size(in: width - 0.1) == 12.75)
    // Cut off rather than too small to read.
    #expect(size(in: width / 2) == 9.75)
}

@MainActor @Test func aLongPhraseTakesTwoLinesAndNoMore() {
    let phrase = BannerText("\(longPhrase). \(longPhrase). \(longPhrase).", font: .rounded(16))
    let line = phrase.size()
    let shown = phrase.size(within: 480, lines: 2)
    #expect(shown.width <= 480)
    #expect(shown.height > line.height * 1.5)
    #expect(shown.height < line.height * 2.5)
    #expect(phrase.size(within: 480).height > line.height * 2.5)
}

// MARK: - Buttons

@MainActor @Test(arguments: [false, true])
func theButtonsSpreadOverTheirRow(isStrict: Bool) throws {
    let buttons = countdown(isStrict: isStrict).buttons
    let row = CGRect(x: 20, y: 12, width: 400, height: 34)
    var leftToRight = BannerButtonRow(buttons)
    leftToRight.place(in: row, rightToLeft: false)
    let order: [BreakCardPointer.Button] = (isStrict ? [] : [.snooze, .snoozeFor, .stop])
        + [.removeMinute, .addMinute, .restart]
    let first = try #require(isStrict ? leftToRight.noteFrame : leftToRight.frames[.snooze])
    #expect(leftToRight.frames.sorted { $0.value.minX < $1.value.minX }.map(\.key) == order)
    #expect(first.minX == row.minX)
    #expect(try #require(leftToRight.frames[.restart]).maxX == row.maxX)

    var rightToLeft = BannerButtonRow(buttons)
    rightToLeft.place(in: row, rightToLeft: true)
    for (button, frame) in leftToRight.frames {
        let mirrored = try #require(rightToLeft.frames[button])
        #expect(abs(mirrored.minX - (row.minX + row.maxX - frame.maxX)) < 0.001)
        #expect(mirrored.width == frame.width)
    }
}

@MainActor @Test func theButtonsFitTheirNaturalWidthAndANarrowerOne() throws {
    var natural = BannerButtonRow(countdown().buttons)
    let width = natural.width
    natural.place(in: CGRect(x: 0, y: 0, width: width, height: 34), rightToLeft: false)
    #expect(natural.width == width)

    // The texts shrink for the rest to keep its size, and no button goes over the next.
    var narrow = BannerButtonRow(countdown().buttons)
    narrow.place(in: CGRect(x: 0, y: 0, width: width - 15, height: 34), rightToLeft: false)
    #expect(narrow.width <= width - 15)
    #expect(narrow.frames[.restart]?.width == natural.frames[.restart]?.width)
    let frames = narrow.frames.values.sorted { $0.minX < $1.minX }
    for (button, next) in zip(frames, frames.dropFirst()) { #expect(button.maxX < next.minX) }
}

/// A Retina display measures symbols in half points, but a banner has the same natural size on every display.
@MainActor @Test func theButtonsNaturalWidthIsInWholePoints() {
    let width = BannerButtonRow(countdown().buttons).width
    #expect(width == width.rounded())
}

/// The banner's view finds the button at the pointer where the card draws it, which is in the phrase's place, or beside
/// it or below it in a banner with room for both.
@MainActor @Test(arguments: [1, 1.5, 3])
func theButtonsStayOnTheCard(widened: CGFloat) {
    let card = card(countdown(phrase: longPhrase), widened: widened)
    #expect(card.buttons.frames.count == 6)
    for frame in card.buttons.frames.values { #expect(card.bounds.contains(frame)) }
}

@MainActor @Test(arguments: [1, 3])
func theButtonsTakeThePhrasesPlaceUnlessBothFit(widened: CGFloat) {
    let card = card(countdown(phrase: longPhrase), widened: widened)
    let hidden: CGFloat = widened == 1 ? 0 : 1
    /// How much the phrase and the buttons show, which the card adds after the tide and the sloth.
    func shown() -> [CGFloat] { card.subviews[2...3].map(\.alphaValue) }
    #expect(shown() == [1, hidden])
    card.pointer.moved(to: CGPoint(x: 100, y: 29), onScreen: .zero, over: card.buttons.frames)
    #expect(shown() == [hidden, 1])
}

// MARK: - Colors

/// A window on a display that isn't in color.
private final class GrayWindow: NSWindow {
    override var colorSpace: NSColorSpace? {
        get { .genericGamma22Gray }
        set {}
    }
}

@MainActor @Test func aGrayscaleDisplayShowsTheCardToo() {
    let card = card(countdown())
    let window = GrayWindow(contentRect: card.bounds, styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = card
    // A window that isn't on screen gives its views their layers, but doesn't ask them to draw.
    window.displayIfNeeded()
    card.subviews.forEach { $0.updateLayer() }
    // The sloth, the phrase, the buttons and the time.
    #expect(card.subviews.filter { $0.layer?.contents != nil }.count == 4)
}

/// The overlay observes the key by the name of a property, as KVO needs.
@Test func theObservedAccentColorIsTheSavedOne() {
    #expect(#keyPath(UserDefaults.accentColor) == DefaultsKey.accentColor)
}

// MARK: - VoiceOver

@MainActor @Test func voiceOverReadsTheTimeBeforeTheButtons() throws {
    let card = card(countdown())
    let elements = try #require(card.accessibilityChildrenInNavigationOrder() as? [NSView])
    #expect(card.accessibilityLabel() == "Short break")
    #expect(elements.first?.accessibilityValue() as? String == "Rest, 2 minutes remaining")
    #expect(elements.dropFirst().map { $0.accessibilityLabel() }
        == ["Snooze for 2 minutes", "End short break", "Remove a minute", "Add a minute", "Restart Timer"])
    #expect(([card] + elements).allSatisfy { $0.isAccessibilityEnabled() })
}

/// Another work interval changes the lengths to choose from, on a banner that stays as it is for the rest.
@MainActor @Test func voiceOverOffersTheOtherSnoozeLengths() throws {
    let countdown = countdown()
    let card = card(countdown)
    let snooze = try #require(card.accessibilityChildrenInNavigationOrder()?.dropFirst().first as? NSView)
    #expect(snooze.accessibilityCustomActions()?.map(\.name) == ["Snooze for 20 seconds", "Snooze for 1 minute",
                                                                 "Snooze for 5 minutes", "Snooze for 10 minutes"])
    countdown.timer.configure(workDuration: 5 * 60, breakDuration: 120, at: 0)
    #expect(snooze.accessibilityCustomActions()?.map(\.name) == ["Snooze for 20 seconds", "Snooze for 1 minute",
                                                                 "Snooze for 5 minutes"])
}

@MainActor @Test func aStrictBreakHasANoteForVoiceOver() throws {
    let card = card(countdown(isStrict: true))
    let elements = try #require(card.accessibilityChildrenInNavigationOrder() as? [NSView])
    #expect(elements.compactMap { $0.accessibilityValue() as? String }.contains(StatusText.strictBreakNote()))
    #expect(elements.compactMap { $0.accessibilityLabel() } == ["Remove a minute", "Add a minute", "Restart Timer"])
    // − waits for a minute that was added.
    #expect(elements.filter { !$0.isAccessibilityEnabled() }.map { $0.accessibilityLabel() } == ["Remove a minute"])
}

@MainActor @Test func voiceOverFindsWhatTheCardDrawsAtAPoint() throws {
    let card = card(countdown())
    let window = NSWindow(contentRect: card.bounds, styleMask: .borderless, backing: .buffered, defer: true)
    window.contentView = card
    func element(at point: CGPoint) -> NSView {
        card.element(onScreenAt: window.convertPoint(toScreen: card.convert(point, to: nil)))
    }
    for (button, label) in [(BreakCardPointer.Button.snooze, "Snooze for 2 minutes"),
                            // The arrow's lengths are actions of Snooze.
                            (.snoozeFor, "Snooze for 2 minutes"), (.stop, "End short break"),
                            (.addMinute, "Add a minute")] {
        let frame = try #require(card.buttons.frames[button])
        #expect(element(at: CGPoint(x: frame.midX, y: frame.midY)).accessibilityLabel() == label)
    }
    let time = try #require(card.accessibilityChildrenInNavigationOrder()?.first as? NSView)
    #expect(element(at: CGPoint(x: time.frame.midX, y: time.frame.midY)) === time)
    #expect(element(at: CGPoint(x: 29, y: 29)) === card)
}

// MARK: - Changes of the countdown

@MainActor @Test func aMinuteCanOnlyBeRemovedWhileThereIsOneLeft() async throws {
    let countdown = countdown(breakDuration: 62)
    var steps: [TimeInterval] = []
    let card = card(countdown) { if case .moveCountdown(let step) = $0 { steps.append(step) } }
    let elements = try #require(card.accessibilityChildrenInNavigationOrder() as? [NSView])
    let removeMinute = try #require(elements.first { $0.accessibilityLabel() == "Remove a minute" })

    countdown.timer.tick(at: 2, activity: .active)
    await cardFollowsChanges()
    #expect(!card.buttons.state.minuteButtonEnabled(.removeMinute))
    #expect(!removeMinute.isAccessibilityEnabled())
    #expect(!removeMinute.accessibilityPerformPress())
    #expect(steps.isEmpty)

    countdown.timer.restart(at: 2)
    await cardFollowsChanges()
    #expect(card.buttons.state.minuteButtonEnabled(.removeMinute))
    #expect(removeMinute.isAccessibilityEnabled())
    #expect(removeMinute.accessibilityPerformPress())
    #expect(steps == [-60])
}

@MainActor @Test func aTimeWithAnotherDigitMovesNothingElse() async throws {
    let countdown = countdown(breakDuration: 590)
    let card = card(countdown)
    let time = try #require(card.accessibilityChildrenInNavigationOrder()?.first as? NSView)
    let buttons = card.buttons.frames

    countdown.timer.tick(at: 1, activity: .active)
    await cardFollowsChanges()
    let fourDigits = time.frame
    countdown.timer.moveCountdown(by: 60, at: 1)
    await cardFollowsChanges()
    #expect(countdown.timer.formattedBreakTime == "10:49")
    #expect(time.frame.width > fourDigits.width)
    #expect(time.frame.maxX == fourDigits.maxX)
    #expect(card.buttons.frames == buttons)
    card.layoutSubtreeIfNeeded()
    #expect(card.buttons.frames == buttons)
}
