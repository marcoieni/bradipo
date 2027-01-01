import CoreGraphics
import Foundation

/// What the pointer is doing on a break banner: whether it has moved onto the banner, which brings up the banner's
/// buttons in place of its phrase, and the button it's on or holds down.
///
/// A banner with room for its phrase and its buttons at once, as `BreakCardLayout` says, shows both wherever the
/// pointer is. Its buttons take clicks by the same rules, so a click on one presses it the first time, as the pointer
/// moved onto the banner to get there. Only a click under a pointer that hasn't moved since the banner came up presses
/// none, as it was most likely meant for what was there before.
///
/// The banner's view takes every mouse event itself, so that a press anywhere, also on a button, can turn into a drag
/// that moves the banner. This says what those events come to. Points and frames are measured from the card's top-left
/// corner, and locations on screen as AppKit measures them.
public struct BreakCardPointer: Equatable, Sendable {
    public enum Button: Hashable, Sendable {
        /// Snoozes the break for the snooze length set.
        case snooze
        /// The arrow beside it, which opens the menu of other lengths.
        case snoozeFor
        case stop
        case removeMinute
        case addMinute
        /// Starts the break over at its full length.
        case restart

        /// How far the button moves the countdown, back or forward, if it's one of the buttons that do.
        public var countdownStep: TimeInterval? {
            switch self {
            case .removeMinute: -BreakTimer.countdownStep
            case .addMinute: BreakTimer.countdownStep
            case .snooze, .snoozeFor, .stop, .restart: nil
            }
        }
    }

    /// Whether the banner shows its buttons: once the pointer has moved onto it, and for as long as it's held, as the
    /// pointer can run ahead of a banner it drags.
    ///
    /// A banner that comes up under a pointer at rest shows its phrase until the pointer moves.
    public private(set) var isOver = false
    public private(set) var hovered: Button?
    /// The button held down, until the press is let go or turns into a drag.
    public private(set) var pressed: Button?
    private var isHeld = false
    private var isDragging = false
    /// Where the pointer was on screen as the banner came up, until it moves from there or presses the banner. A
    /// banner that wasn't told has none, so the first move it's told of brings up its buttons.
    private var restingAt: CGPoint?
    /// Whether a press among the quick clicks under way, a click of its own and those that repeat it, came while the
    /// banner showed its phrase, until the pointer leaves the banner.
    private var clicksLandedOnPhrase = false

    public init() {}

    /// The banner comes up on screen, with the pointer at `location`.
    ///
    /// AppKit tells a banner that comes up under the pointer that the pointer entered it, though the pointer didn't
    /// move. So until the pointer is somewhere else than `location`, or presses the banner, the banner keeps showing
    /// its phrase.
    public mutating func appears(withPointerAt location: CGPoint) {
        restingAt = location
    }

    /// The button drawn at `point`, going by where `frames` put each one.
    ///
    /// The buttons are drawn as capsules, Snooze and its arrow as the two ends of one. The buttons that take and add a
    /// minute and the one that restarts the break are the three parts of another, so the one that adds a minute, in the
    /// middle, has no round end. The corners of a frame that its capsule rounds off show the banner, so a click there
    /// is none on the button.
    public static func button(at point: CGPoint, in frames: [Button: CGRect]) -> Button? {
        guard let (button, frame) = frames.first(where: { $0.value.contains(point) }) else { return nil }
        let parts: [Button] = switch button {
        case .snooze, .snoozeFor: [.snooze, .snoozeFor]
        case .removeMinute, .addMinute, .restart: [.removeMinute, .addMinute, .restart]
        case .stop: []
        }
        let capsule = parts.compactMap { frames[$0] }.reduce(frame) { $0.union($1) }
        // A capsule is every point within its radius of the line between the centers of its round ends.
        let radius = capsule.height / 2
        let nearest = CGPoint(x: min(max(point.x, capsule.minX + radius), capsule.maxX - radius), y: capsule.midY)
        return hypot(point.x - nearest.x, point.y - nearest.y) <= radius ? button : nil
    }

    /// The pointer moved to `point` on the banner, or off the banner, where there's no point. `location` is where it
    /// is on screen, which tells a move from the pointer at rest where it was as the banner came up.
    public mutating func moved(to point: CGPoint?, onScreen location: CGPoint, over frames: [Button: CGRect]) {
        guard location != restingAt else { return }
        restingAt = nil
        // The clicks that landed on the phrase came with the pointer on the banner, also when the banner came up under
        // it between them. Quick clicks that go on somewhere else take the pointer off the banner first, so one that
        // then comes back lands on the buttons that show, and presses the one it's on.
        if point == nil { clicksLandedOnPhrase = false }
        track(point, over: frames)
    }

    /// Says where the pointer is: at `point` on the banner, or off the banner, where there's no point.
    private mutating func track(_ point: CGPoint?, over frames: [Button: CGRect]) {
        isOver = point != nil || isHeld
        // A banner that's being dragged moves under the pointer, which is on whatever it grabbed.
        hovered = isDragging ? nil : point.flatMap { Self.button(at: $0, in: frames) }
    }

    /// A press began at `point`. It presses the button there, unless it's on one of the banner's resize handles, or
    /// comes before the pointer has moved onto the banner: the banner shows its phrase then, where a button will be.
    /// The press brings up the buttons, as a move would.
    ///
    /// A press that `repeatsClick`, as the second of a double-click does, presses no button either if a click before it
    /// came while the banner showed its phrase, and the pointer hasn't left the banner since. Those clicks were meant
    /// for what was there before, and the first of them brought up the buttons under the rest. Quick clicks that began
    /// on buttons that showed press them, also after one that pressed none, as when it was let go off the button it
    /// pressed.
    public mutating func pressBegan(at point: CGPoint, onResizeHandle: Bool, repeatsClick: Bool,
                                    over frames: [Button: CGRect]) {
        // A click of its own begins new quick clicks, and one that repeats it carries them on.
        clicksLandedOnPhrase = !isOver || (repeatsClick && clicksLandedOnPhrase)
        pressed = !clicksLandedOnPhrase && !onResizeHandle ? Self.button(at: point, in: frames) : nil
        isHeld = true
        isDragging = false
        restingAt = nil
        track(point, over: frames)
    }

    /// The press moved far enough to move or resize the banner, so it's no click, whichever button it began on.
    public mutating func dragBegan() {
        isDragging = true
        pressed = nil
        hovered = nil
    }

    /// The press was let go at `point`, or off the banner, or the banner went away under it. Returns the button that
    /// was clicked, if any: the one pressed, let go where it was pressed without a drag in between.
    public mutating func pressEnded(at point: CGPoint?, over frames: [Button: CGRect]) -> Button? {
        let clicked = pressed.flatMap { button in
            point.flatMap { Self.button(at: $0, in: frames) } == button ? button : nil
        }
        pressed = nil
        isHeld = false
        isDragging = false
        track(point, over: frames)
        return clicked
    }
}
