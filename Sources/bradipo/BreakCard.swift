import AppKit
import BradipoCore
import Observation
import SwiftUI

/// The card of a break's banner: the sloth, the phrase, the buttons and the time left, over the tide.
///
/// Each part that changes apart from the others has a layer of its own. So a tick draws only the digits again, a move
/// of the pointer only the buttons, and Core Animation fades between the phrase and the buttons without the app.
final class BreakCard: NSView {
    /// The widest the phrase can be at the banner's natural size. A phrase can be any length. Left alone, the banner
    /// would grow to the display's width and then shrink its text to fit. So a phrase wider than this goes on to a
    /// second line, which the banner is tall enough for, and ends in an ellipsis if it's longer still. A line takes
    /// about 60 Latin letters, and fewer of wider characters.
    private static let phraseLimit: CGFloat = 480
    /// What the sloth, the divider and the space around the card's parts take of its width at its natural size. The
    /// rest is for the phrase or the buttons, and for the time.
    private static let surroundings: CGFloat = 8 + 42 + 12 + 12 + 1 + 12 + 20
    private static let sloth = NSImage(named: "Sloth.svg")

    let countdown: BreakCountdown
    /// What the card's buttons do. VoiceOver presses them here. The banner's view hands on the clicks, which it tracks,
    /// and the lengths of the snooze arrow's menu.
    let act: (BreakOverlay.BannerAction) -> Void
    /// What the card and its parts measure at its natural size. They're only measured as its banner is made, so the
    /// banner has the same layout for as long as it keeps its size.
    let parts: BreakCardLayout.Parts
    /// What the pointer is doing on the banner. The banner's view tracks it, and the card draws it.
    var pointer = BreakCardPointer() {
        didSet {
            buttonsPart.needsDisplay = true
            if pointer.isOver != oldValue.isOver { fade() }
        }
    }
    /// The buttons, and where the card draws each, measured from its top-left corner.
    private(set) var buttons: BannerButtonRow

    private var accent = BreakAccent.saved
    private var phrase: BannerText
    private var phraseFrame = CGRect.zero
    private var slothFrame = CGRect.zero
    private var divider = CGRect.zero
    private var time = BannerText("", font: .digits(14))
    /// Where the time goes, with room for five digits. Adding minutes can take a break under 10:00 past it, which takes
    /// another digit. The banner is measured once, so it keeps room for one from the start, beside the divider, and the
    /// buttons don't shrink or move as the digit comes.
    private var timeRoom = CGRect.zero
    /// Whether the banner is large enough for the phrase and the buttons at once.
    private var showsBoth = false

    private let tide = TideView()
    private lazy var slothPart = CardPart { [unowned self] in drawSloth() }
    private lazy var phrasePart = CardPart { [unowned self] in
        phrase.draw(in: phraseFrame, color: Color.cream.fixed)
    }
    private lazy var buttonsPart = CardPart { [unowned self] in
        buttons.draw(pointer: pointer, accent: accent, rightToLeft: isRightToLeft)
    }
    private lazy var timePart = CardPart { [unowned self] in drawTime() }

    /// The buttons for VoiceOver, which finds them also while the phrase shows in their place, and their tooltips.
    private var controls: [BreakCardPointer.Button: NSView] = [:]
    private var strictNote: NSView?
    /// The time for VoiceOver. It's over where the card draws it.
    private let spokenTime: SpokenTime

    init(countdown: BreakCountdown, act: @escaping (BreakOverlay.BannerAction) -> Void) {
        self.countdown = countdown
        self.act = act
        phrase = BannerText(countdown.phrase, font: .rounded(16))
        buttons = BannerButtonRow(countdown.buttons)
        let line = phrase.size()
        let shown = phrase.size(within: Self.phraseLimit, lines: 2).width
        let whole = shown < line.width ? max(shown, TwoLineWidth.narrowest(for: phrase)) : line.width
        let width = Self.surroundings + max(shown, buttons.width) + BannerText("00:00", font: time.font).size().width
        parts = BreakCardLayout.Parts(card: CGSize(width: width.rounded(.up), height: 58), phraseLine: line,
                                      phraseWidth: shown, wholePhraseWidth: whole,
                                      buttons: CGSize(width: buttons.width, height: buttons.height))
        spokenTime = SpokenTime(countdown)
        super.init(frame: CGRect(origin: .zero, size: parts.card))
        wantsLayer = true
        // The tide drains in the card's shape, so its layer draws that too. Everything else goes over it.
        tide.layer?.cornerCurve = .continuous
        tide.layer?.masksToBounds = true
        tide.layer?.borderWidth = 1
        tide.layer?.borderColor = Color.cream.opacity(0.24).fixed.cgColor
        tide.layer?.backgroundColor = accent.background.fixed.cgColor
        for part in [tide, slothPart, phrasePart, buttonsPart, timePart] { addSubview(part) }
        addControls()
        // The buttons are followed apart from the time, so that a tick only draws them again when one changes. That's −
        // or +, as the overlay makes the banner again for another snooze length.
        follow { $0.showButtons() }
        follow { $0.showTime() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }
    private var isRightToLeft: Bool { userInterfaceLayoutDirection == .rightToLeft }
    /// How many points a pixel of the card's display takes.
    private var pixel: CGFloat { 1 / (window?.backingScaleFactor ?? 1) }

    /// Runs `show` now, and again each time what it reads of the countdown changes. The parts draw copies of that: from
    /// macOS 26, AppKit would follow what they read themselves too, and draw them twice.
    private func follow(_ show: @escaping @MainActor @Sendable (BreakCard) -> Void) {
        withObservationTracking {
            show(self)
        } onChange: { [weak self] in
            // It's called just before the change, so the run loop shows it after.
            DispatchQueue.main.async { self?.follow(show) }
        }
    }

    /// Draws the card again in the colors, with the contrast and with the motion chosen by now.
    func restyle() {
        accent = .saved
        tide.layer?.backgroundColor = accent.background.fixed.cgColor
        buttonsPart.needsDisplay = true
        timePart.needsDisplay = true
        showTide()
    }

    private func showButtons() {
        buttons.state = countdown.buttons
        buttonsPart.needsDisplay = true
        for (button, control) in controls where button.countdownStep != nil {
            control.setAccessibilityEnabled(buttons.state.minuteButtonEnabled(button))
        }
    }

    private func showTime() {
        let string = countdown.timer.formattedBreakTime
        if string != time.string {
            placeTime(string, font: time.font)
            NSAccessibility.post(element: spokenTime, notification: .valueChanged)
        }
        showTide()
    }

    private func showTide() {
        tide.show(timer: countdown.timer, moving: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
                  scale: window?.backingScaleFactor ?? 1, tint: accent.tide.fixed.cgColor)
    }

    /// Puts the time at the end of its room.
    private func placeTime(_ string: String, font: NSFont) {
        time = BannerText(string, font: font, pixel: pixel)
        let width = time.size().width
        spokenTime.frame = CGRect(x: isRightToLeft ? timeRoom.minX : timeRoom.maxX - width, y: timeRoom.minY,
                                  width: width, height: timeRoom.height)
        timePart.needsDisplay = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
        showTide()
    }

    /// Draws text and symbols at their displayed size so they stay sharp as the banner grows.
    override func layout() {
        super.layout()
        let widthScale = bounds.width / parts.card.width
        let heightScale = bounds.height / parts.card.height
        let both = BreakCardLayout(of: parts, in: bounds.size)
        showsBoth = both != nil
        let scale = both?.scale ?? min(widthScale, heightScale)
        phrase = BannerText(phrase.string, font: .rounded(16 * (both?.phraseScale ?? scale)), pixel: pixel)
        buttons = BannerButtonRow(buttons.state, scale: both?.buttonScale ?? scale, pixel: pixel)
        let timeFont = NSFont.digits(14 * scale)
        let timeSize = BannerText("00:00", font: timeFont, pixel: pixel).size()

        // In a banner stretched wider than its height scales it, a phrase that needs more room takes it, with the label
        // growing up to the banner's width, so the banner shows more of a long phrase, on fewer lines. Any other banner
        // keeps the phrase within its limit, scaled, so that its lines break where they do at the natural size. The row
        // is a little wider than that, as the natural width is rounded up to a whole point, and scaled up, that's room
        // enough to move a word up a line.
        let stretched = both == nil && widthScale > heightScale
        let surroundings = Self.surroundings * scale + timeSize.width
        let wanted = surroundings + max(phrase.size().width, buttons.width)
        let width = both?.width ?? (stretched ? max(wanted, parts.card.width * scale) : .infinity)
        let label = min(width, bounds.width)
        let room = label - surroundings

        let buttonsWidth = both?.buttonsWidth ?? room
        let spacing = both?.spacing ?? 0
        let phraseRoom = switch both?.place {
        case .besidePhrase: room - buttonsWidth - spacing
        case .belowPhrase: room
        case nil: stretched ? room : min(room, Self.phraseLimit * scale)
        }
        let phraseHeight = phrase.size(within: phraseRoom, lines: 2).height
        // The phrase's line has some space of its own above it, so with the buttons below it, the two look centered
        // with as much below them as between them.
        let isBelow = both?.place == .belowPhrase
        let phraseOffset = isBelow ? -(buttons.height / 2 + spacing) : 0
        let buttonsOffset = isBelow ? phraseHeight / 2 : 0

        /// Where something goes that starts this far from the card's leading edge, in the middle but for `offset`.
        func place(_ start: CGFloat, _ width: CGFloat, _ height: CGFloat, offset: CGFloat = 0) -> CGRect {
            CGRect(x: isRightToLeft ? bounds.width - start - width : start,
                   y: (bounds.height - height) / 2 + offset, width: width, height: height)
        }
        let start = (bounds.width - label) / 2
        slothFrame = place(start + 8 * scale, 42 * scale, 42 * scale)
        let middle = start + 62 * scale
        phraseFrame = place(middle, phraseRoom, phraseHeight, offset: phraseOffset)
        let end = middle + room
        buttons.place(in: place(end - buttonsWidth, buttonsWidth, buttons.height, offset: buttonsOffset),
                      rightToLeft: isRightToLeft)
        divider = place(end + 12 * scale, scale, 18 * scale)
        timeRoom = place(end + 25 * scale, timeSize.width, timeSize.height)

        tide.layer?.cornerRadius = min(29, bounds.height / 2)
        tide.frame = bounds
        slothPart.cover(slothFrame)
        // The marks of some scripts reach out of their line.
        phrasePart.cover(phraseFrame.insetBy(dx: -4 * scale, dy: -8 * scale))
        buttonsPart.cover(buttons.frame)
        timePart.cover(divider.union(timeRoom))
        placeTime(time.string, font: timeFont)
        for (button, control) in controls { control.frame = buttons.frames[button] ?? .zero }
        if let snooze = buttons.frames[.snooze], let arrow = buttons.frames[.snoozeFor] {
            controls[.snooze]?.frame = snooze.union(arrow)
        }
        if let note = buttons.noteFrame { strictNote?.frame = note }
        showParts()
    }

    /// The buttons take the phrase's place once the pointer has moved onto the banner. The banner is as wide as the
    /// wider of the two needs, so that it's the same size with either. They fade in place: the banner's view finds the
    /// button at the pointer by where each is drawn, which mustn't move meanwhile. In a banner with room for both,
    /// they're always there, beside the phrase or below it.
    private func showParts() {
        phrasePart.alphaValue = showsBoth || !pointer.isOver ? 1 : 0
        buttonsPart.alphaValue = showsBoth || pointer.isOver ? 1 : 0
    }

    private func fade() {
        let timing = CAMediaTimingFunction(name: .easeOut)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = timing
            context.allowsImplicitAnimation = true
            showParts()
        }
        // The button at the pointer lights up or goes dark along with it: from the picture drawn last to the next one.
        let light = CABasicAnimation(keyPath: "contents")
        light.fromValue = buttonsPart.layer?.contents
        light.duration = 0.18
        light.timingFunction = timing
        // It can take a frame to begin.
        light.fillMode = .backwards
        buttonsPart.layer?.add(light, forKey: "light")
    }

    private func drawSloth() {
        Color.sky.fixed.setFill()
        NSBezierPath(cgPath: Circle().path(in: slothFrame.aligned(to: pixel)).cgPath).fill()
        let margin = slothFrame.width / 14
        Self.sloth?.draw(in: slothFrame.insetBy(dx: margin, dy: margin).aligned(to: pixel), from: .zero,
                         operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    private func drawTime() {
        accent.divider.opacity(0.40).fixed.setFill()
        divider.aligned(to: pixel).fill(using: .sourceOver)
        time.draw(in: spokenTime.frame, color: accent.countdown.fixed)
    }

    /// Adds what VoiceOver reads and presses, and the tooltips of the buttons that show no words. They're clear views
    /// over where the card draws each.
    private func addControls() {
        let state = buttons.state
        func add(_ button: BreakCardPointer.Button, _ action: BreakOverlay.BannerAction) -> CardControl {
            let control = CardControl { [act] in act(action) }
            controls[button] = control
            addSubview(control)
            return control
        }
        if state.canStopBreak {
            let snooze = add(.snooze, .snooze(for: nil))
            let title = state.snoozeLength.map(snoozeDescription) ?? String(bradipo: "Snooze until working hours")
            let timedTitle = state.snoozeLength.map { StatusText.snoozeTitle(lasting: $0) }
            snooze.setAccessibilityLabel(title)
            snooze.setAccessibilityUserInputLabels([timedTitle, String(bradipo: "Snooze"), title].compactMap { $0 })
            snooze.otherActions = { [unowned self] in otherSnoozes() }
            // VoiceOver has the lengths of the arrow's menu as actions of the snooze button, so it's only a tooltip.
            let arrow = NSView()
            arrow.toolTip = String(bradipo: "Snooze for another length")
            controls[.snoozeFor] = arrow
            addSubview(arrow)
            let stop = add(.stop, .stop)
            let end = state.breakKind == .short ? String(bradipo: "End short break") : String(bradipo: "End long break")
            stop.setAccessibilityLabel(end)
            stop.setAccessibilityUserInputLabels([String(bradipo: "Stop"), end])
        } else {
            let note = NSView()
            note.setAccessibilityElement(true)
            note.setAccessibilityEnabled(true)
            note.setAccessibilityRole(.staticText)
            note.setAccessibilityValue(StatusText.strictBreakNote())
            strictNote = note
            addSubview(note)
        }
        let signs: [(BreakCardPointer.Button, BreakOverlay.BannerAction, String)] = [
            (.removeMinute, .moveCountdown(by: -BreakTimer.countdownStep), String(bradipo: "Remove a minute")),
            (.addMinute, .moveCountdown(by: BreakTimer.countdownStep), String(bradipo: "Add a minute")),
            (.restart, .restart, String(bradipo: "Restart Timer")),
        ]
        for (button, action, title) in signs {
            let control = add(button, action)
            control.setAccessibilityLabel(title)
            control.toolTip = title
        }
        addSubview(spokenTime)
        setAccessibilityElement(true)
        setAccessibilityEnabled(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel(state.breakKind.title())
        // VoiceOver reads what the break is about, and how long it has left, before the buttons, which are ahead of it.
        let elements = subviews.filter { $0.isAccessibilityElement() }
        setAccessibilityChildrenInNavigationOrder([spokenTime] + elements.filter { $0 !== spokenTime })
    }

    /// The button or the text that VoiceOver finds at a point on screen, or else the card.
    func element(onScreenAt point: NSPoint) -> NSView {
        subviews.first { $0.isAccessibilityElement() && $0.accessibilityFrame().contains(point) } ?? self
    }

    /// The lengths of the snooze arrow's menu, which snooze the break from VoiceOver's list of actions.
    private func otherSnoozes() -> [NSAccessibilityCustomAction] {
        countdown.buttons.otherSnoozeLengths.map { length in
            NSAccessibilityCustomAction(name: snoozeDescription(length)) { [weak self] in
                self?.act(.snooze(for: length))
                return true
            }
        }
    }

    private func snoozeDescription(_ length: TimeInterval) -> String {
        String(bradipo: "Snooze for \(BreakTimer.spoken(seconds: Int(length)))")
    }

    /// Whether a card of `size` has room for the phrase and the buttons at once, so that both always show.
    func showsPhraseAndButtons(in size: CGSize) -> Bool {
        BreakCardLayout(of: parts, in: size) != nil
    }
}

/// Draws a part of the card on a layer of its own, in the card's coordinates.
///
/// It draws a picture in the colors of its display, which the window server takes as it is. AppKit's own drawing of a
/// view would take the app three times as long for the time at each tick, and wake it twice more.
private final class CardPart: NSView {
    private let content: () -> Void

    init(content: @escaping () -> Void) {
        self.content = content
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    /// Draws the part again on a layer over `area` of the card, in whole pixels.
    func cover(_ area: CGRect) {
        frame = superview?.backingAlignedRect(area, options: .alignAllEdgesOutward) ?? area
        setBoundsOrigin(frame.origin)
        needsDisplay = true
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let window else { return }
        // A display can be grayscale, whose color space a bitmap of this format can't have.
        let displaySpace = window.colorSpace?.cgColorSpace
        guard let space = displaySpace?.model == .rgb ? displaySpace : CGColorSpace(name: CGColorSpace.sRGB)
        else { return }
        let scale = window.backingScaleFactor
        let size = convertToBacking(bounds).size
        let format = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: space, bitmapInfo: format) else { return }
        // From the top down, as the card measures.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -bounds.minX, y: -bounds.minY)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        content()
        NSGraphicsContext.restoreGraphicsState()
        layer?.contentsScale = scale
        layer?.contents = context.makeImage()
    }
}

/// A button of the card as VoiceOver reads and presses it. Voice Control takes any of its names, or its title if it
/// has none.
private final class CardControl: NSView {
    private let action: () -> Void
    /// What else the button offers VoiceOver. It's made as VoiceOver asks, since another work interval can change the
    /// snooze lengths to choose from.
    var otherActions: () -> [NSAccessibilityCustomAction] = { [] }

    init(action: @escaping () -> Void) {
        self.action = action
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityEnabled(true)
        // VoiceOver would otherwise read the tooltip after the title, which says the same.
        setAccessibilityHelp("")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func accessibilityPerformPress() -> Bool {
        guard isAccessibilityEnabled() else { return false }
        action()
        return true
    }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? { otherActions() }
}

/// The time left as VoiceOver reads it. It's only put in words when VoiceOver asks.
private final class SpokenTime: NSView {
    private let countdown: BreakCountdown

    init(_ countdown: BreakCountdown) {
        self.countdown = countdown
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityEnabled(true)
        setAccessibilityRole(.staticText)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The group names the break, so it only needs to read a phrase that says something else.
    override func accessibilityValue() -> Any? {
        let remaining = countdown.timer.spokenRemainingTime()
        return countdown.phrase == countdown.timer.breakKind.title() ? remaining : "\(countdown.phrase), \(remaining)"
    }
}

/// The banner's buttons at one size, in a row: Snooze, its arrow and Stop, or the note of a strict break in their
/// place, then −, + and restart.
@MainActor
struct BannerButtonRow {
    private struct Symbol {
        let image: NSImage
        /// The room that it takes, which can be less than the image has.
        let width: CGFloat

        init?(_ name: String, size: CGFloat, pixel: CGFloat) {
            func symbol(at size: CGFloat) -> NSImage? {
                NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                    .withSymbolConfiguration(.init(pointSize: size, weight: .bold))
            }
            guard let image = symbol(at: size) else { return nil }
            self.image = image
            let width = image.alignmentRect.width
            // AppKit measures for the display that the app was launched on, which is to half a point for a Retina one.
            // Where that's no whole pixel, it takes the true width, as measured at many times the size, rounded.
            if pixel == 1, width != width.rounded(), let large = symbol(at: size * 64) {
                self.width = (large.alignmentRect.width / 64).rounded()
            } else {
                self.width = width
            }
        }
    }

    /// A button, or the note: what it shows, and the space around that.
    @MainActor
    private struct Label {
        var button: BreakCardPointer.Button?
        var symbol: Symbol?
        var text: BannerText?
        let leading: CGFloat
        var spacing: CGFloat = 0
        let trailing: CGFloat
        var frame = CGRect.zero

        var width: CGFloat {
            leading + (symbol?.width ?? 0) + spacing + (text?.size().width ?? 0) + trailing
        }

        /// Makes the text smaller for the label to be no wider than `width`.
        mutating func shrink(to width: CGFloat) {
            guard var text else { return }
            text.shrink(to: width - (self.width - text.size().width))
            self.text = text
        }

        func draw(color: NSColor, pixel: CGFloat, rightToLeft: Bool) {
            var start = leading
            /// Where something of this size goes that takes `width` from `start`, from the label's leading edge.
            func place(_ size: CGSize, width: CGFloat) -> CGRect {
                CGRect(x: rightToLeft ? frame.maxX - start - width : frame.minX + start,
                       y: frame.midY - size.height / 2, width: size.width, height: size.height)
            }
            if let symbol {
                let image = symbol.image
                let solid = NSImage.SymbolConfiguration(paletteColors: [color.withAlphaComponent(1)])
                image.withSymbolConfiguration(image.symbolConfiguration.applying(solid))?
                    .draw(in: place(image.size, width: symbol.width).aligned(to: pixel), from: .zero,
                          operation: .sourceOver, fraction: color.alphaComponent, respectFlipped: true, hints: nil)
                start += symbol.width + spacing
            }
            if let text {
                let size = text.size()
                text.draw(in: place(size, width: size.width), color: color)
            }
        }
    }

    /// Which buttons there are, and which of them are enabled.
    var state: BannerButtons
    private let scale: CGFloat
    private let pixel: CGFloat
    /// The labels in their order, with the parts of one control together, on the capsule they share.
    private var capsules: [[Label]]
    /// Where the row is in the card.
    private(set) var frame = CGRect.zero
    private(set) var frames: [BreakCardPointer.Button: CGRect] = [:]
    /// Where the note of a strict break is.
    private(set) var noteFrame: CGRect?

    /// - Parameter pixel: How many points a pixel takes where the row is drawn. It's a whole one for a banner's natural
    ///   size, which is then the same on every display.
    init(_ state: BannerButtons, scale: CGFloat = 1, pixel: CGFloat = 1) {
        self.state = state
        self.scale = scale
        self.pixel = pixel
        func text(_ string: String) -> BannerText { BannerText(string, font: .rounded(13 * scale), pixel: pixel) }
        func symbol(_ name: String, _ size: CGFloat) -> Symbol? { Symbol(name, size: size * scale, pixel: pixel) }
        func sign(_ button: BreakCardPointer.Button, _ name: String) -> Label {
            Label(button: button, symbol: symbol(name, 11), leading: 11 * scale, trailing: 11 * scale)
        }
        if state.canStopBreak {
            // Outside working hours, a snoozed break waits for them, however long that is.
            let title = state.snoozeLength.map { StatusText.snoozeTitle(lasting: $0) } ?? String(bradipo: "Snooze")
            capsules = [[Label(button: .snooze, symbol: symbol("zzz", 11), text: text(title), leading: 13 * scale,
                               spacing: 6 * scale, trailing: 13 * scale)],
                        [Label(button: .stop, text: text(String(bradipo: "Stop")), leading: 13 * scale,
                               trailing: 13 * scale)]]
            // The arrow's menu is for another length than the button's own, so it needs one to offer.
            if state.hasSnoozeChoice {
                capsules[0].append(Label(button: .snoozeFor, symbol: symbol("chevron.down", 10), leading: 8 * scale,
                                         trailing: 10 * scale))
            }
        } else {
            // A strict break has nothing to put there, so the banner says why.
            capsules = [[Label(text: text(StatusText.strictBreakNote()), leading: 6 * scale, trailing: 0)]]
        }
        // After Stop, as the parts of one capsule like Snooze and its arrow: − and +, then restart, which sets the
        // countdown too, back to the break's full length.
        capsules.append([sign(.removeMinute, "minus"), sign(.addMinute, "plus"),
                         sign(.restart, "arrow.counterclockwise")])
    }

    var height: CGFloat { 34 * scale }
    var width: CGFloat { capsules.map(width).reduce(0, +) + gaps }
    private var gaps: CGFloat { CGFloat(capsules.count - 1) * 6 * scale }

    private func width(of capsule: [Label]) -> CGFloat {
        capsule.map(\.width).reduce(0, +) + CGFloat(capsule.count - 1) * scale
    }

    /// Spreads the row over `frame`. As in the menu, the capsule with restart is beside the time it sets, so any room
    /// the buttons don't need, such as in a long phrase's place, goes between Stop and it.
    mutating func place(in frame: CGRect, rightToLeft: Bool) {
        self.frame = frame
        let last = capsules.count - 1
        let room = frame.width - gaps - width(of: capsules[last])
        if last == 2 {
            // One that needs less than half of the room leaves the other the rest.
            let snooze = width(of: capsules[0])
            capsules[1][0].shrink(to: max(room / 2, room - snooze))
            capsules[0][0].shrink(to: room - width(of: capsules[1]) - (snooze - capsules[0][0].width))
        } else {
            capsules[0][0].shrink(to: room)
        }
        var start: CGFloat = 0
        for capsule in capsules.indices {
            if capsule == last { start = frame.width - width(of: capsules[capsule]) }
            for label in capsules[capsule].indices {
                let width = capsules[capsule][label].width
                let place = CGRect(x: rightToLeft ? frame.maxX - start - width : frame.minX + start, y: frame.minY,
                                   width: width, height: frame.height)
                capsules[capsule][label].frame = place
                if let button = capsules[capsule][label].button { frames[button] = place } else { noteFrame = place }
                start += width + scale
            }
            start += 5 * scale
        }
    }

    /// Draws the row in the current graphics context.
    func draw(pointer: BreakCardPointer, accent: BreakAccent, rightToLeft: Bool) {
        // With Increase Contrast, the edges are solid cream, as faint ones don't stand out from the banner.
        let increasesContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        let cream = Color.cream.fixed
        for capsule in capsules {
            guard let first = capsule.first, first.button != nil else {
                capsule.first?.draw(color: cream, pixel: pixel, rightToLeft: rightToLeft)
                continue
            }
            let isStop = first.button == .stop
            let frame = capsule.dropFirst().reduce(first.frame) { $0.union($1.frame) }.aligned(to: pixel)
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(cgPath: Capsule().path(in: frame).cgPath).addClip()
            if !isStop {
                cream.withAlphaComponent(0.11).setFill()
                frame.fill(using: .sourceOver)
            }
            for label in capsule {
                // The button at the pointer turns cream with a dark label, and dims a little while pressed. Keeping the
                // label cream would make it hard to read as the button lights up. A button that isn't enabled has a
                // faint label and doesn't light up.
                let isEnabled = label.button.map { $0.countdownStep == nil || state.minuteButtonEnabled($0) } ?? false
                let isPressed = pointer.pressed == label.button
                let isLit = isEnabled && (isPressed || pointer.hovered == label.button)
                if isLit {
                    cream.withAlphaComponent(isPressed ? 0.8 : 1).setFill()
                    label.frame.aligned(to: pixel).fill(using: .sourceOver)
                }
                label.draw(color: isLit ? accent.background.fixed : cream.withAlphaComponent(isEnabled ? 1 : 0.35),
                           pixel: pixel, rightToLeft: rightToLeft)
            }
            // The hairlines between the parts of the capsule.
            cream.withAlphaComponent(increasesContrast ? 1 : 0.17).setFill()
            for label in capsule.dropFirst() {
                CGRect(x: rightToLeft ? label.frame.maxX : label.frame.minX - scale, y: frame.minY, width: scale,
                       height: frame.height).aligned(to: pixel).fill(using: .sourceOver)
            }
            NSGraphicsContext.restoreGraphicsState()
            if isStop || increasesContrast {
                let path = NSBezierPath(cgPath: Capsule().path(in: frame.insetBy(dx: scale / 2, dy: scale / 2)).cgPath)
                path.lineWidth = scale
                cream.withAlphaComponent(increasesContrast ? 1 : 0.26).setStroke()
                path.stroke()
            }
        }
    }
}

/// A text of the banner's, as AppKit's string drawing measures and draws it.
@MainActor
struct BannerText {
    let string: String
    private(set) var font: NSFont
    /// How many points a pixel takes where it's drawn. Its size is rounded up to whole ones.
    let pixel: CGFloat

    init(_ string: String, font: NSFont, pixel: CGFloat = 1) {
        self.string = string
        self.font = font
        self.pixel = pixel
    }

    /// The room that the text takes: on a line for each of its own, or on as many as `lines` no wider than `width`.
    func size(within width: CGFloat = 0, lines: Int? = nil) -> CGSize {
        let height = lines.map { CGFloat($0) * NSLayoutManager().defaultLineHeight(for: font) + spare } ?? 0
        let size = attributed().boundingRect(with: CGSize(width: width, height: height), options: Self.options).size
        return CGSize(width: (size.width / pixel).rounded(.up) * pixel,
                      height: (size.height / pixel).rounded(.up) * pixel)
    }

    /// Makes the text smaller to fit on a line of `width`, a quarter of a point at a time, down to 0.75 of its size.
    mutating func shrink(to width: CGFloat) {
        let smallest = font.pointSize * 0.75
        // Its own width, as it can look smaller for nothing once that's rounded up to a pixel.
        while attributed().size().width > width, font.pointSize > smallest {
            font = font.withSize((font.pointSize * 4).rounded(.up) / 4 - 0.25)
        }
    }

    /// Draws the text from the top of `frame`, on the lines there's room for. One that needs more ends in an ellipsis.
    func draw(in frame: CGRect, color: NSColor) {
        // The edge that the text starts from goes on a whole pixel, and the width stays what the text was measured in.
        let aligned = frame.aligned(to: pixel)
        let room = CGRect(x: isRightToLeft ? aligned.maxX - frame.width : aligned.minX, y: aligned.minY,
                          width: frame.width, height: frame.height + spare)
        attributed(color: color).draw(with: room, options: Self.options)
    }

    /// Less than a line, offered on top of the lines there's room for. Text drops a line that it's offered a fraction
    /// of a point too little for.
    private var spare: CGFloat { font.pointSize / 2 }

    private static let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .truncatesLastVisibleLine]

    private var isRightToLeft: Bool { NSApplication.shared.userInterfaceLayoutDirection == .rightToLeft }

    private func attributed(color: NSColor = .black) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        // It's measured this way too, as a line that starts from the right also takes the space that it breaks at.
        style.alignment = isRightToLeft ? .right : .left
        // As the rest of the app's text, which doesn't leave a short word alone on its last line, and keeps the space
        // between its letters where it's cut off.
        style.lineBreakStrategy = .standard
        style.allowsDefaultTighteningForTruncation = false
        return NSAttributedString(string: string,
                                  attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
    }
}

private extension CGRect {
    /// The same rectangle with its edges on whole pixels, so that it's drawn sharp.
    func aligned(to pixel: CGFloat) -> CGRect {
        let origin = CGPoint(x: (minX / pixel).rounded() * pixel, y: (minY / pixel).rounded() * pixel)
        return CGRect(x: origin.x, y: origin.y, width: (maxX / pixel).rounded() * pixel - origin.x,
                      height: (maxY / pixel).rounded() * pixel - origin.y)
    }
}

extension NSFont {
    /// The font of the banner's text.
    static func rounded(_ size: CGFloat) -> NSFont {
        let font = systemFont(ofSize: size, weight: .semibold)
        return font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
    }

    /// The font of the banner's countdown.
    static func digits(_ size: CGFloat) -> NSFont { monospacedSystemFont(ofSize: size, weight: .medium) }
}
