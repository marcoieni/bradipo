import CoreGraphics
import Foundation

/// What the pointer is doing on a break banner: whether it has moved onto the banner, which brings up the banner's
/// buttons in place of its phrase, and the button it's on or holds down.
///
/// The banner's view takes every mouse event itself, so that a press anywhere, also on a button, can turn into a drag
/// that moves the banner. This says what those events come to. Points and frames are measured from the card's top-left
/// corner.
public struct BreakCardPointer: Equatable, Sendable {
    /// A button on the banner.
    public enum Button: Hashable, Sendable {
        /// Snoozes the break for the snooze length set.
        case snooze
        /// The arrow beside it, which opens the menu of other lengths.
        case snoozeFor
        case stop
        /// Takes a minute from the break.
        case removeMinute
        /// Adds a minute to the break.
        case addMinute

        /// How far the button moves the countdown, back or forward, if it's one of the buttons that do.
        public var countdownStep: TimeInterval? {
            switch self {
            case .removeMinute: -BreakTimer.countdownStep
            case .addMinute: BreakTimer.countdownStep
            case .snooze, .snoozeFor, .stop: nil
            }
        }
    }

    /// Whether the banner shows its buttons: once the pointer has moved onto it, and for as long as it's held, as the
    /// pointer can run ahead of a banner it drags.
    ///
    /// A banner that comes up under a pointer at rest is told of no move, so it shows its phrase until the pointer
    /// moves.
    public private(set) var isOver = false
    public private(set) var hovered: Button?
    /// The button held down, until the press is let go or turns into a drag.
    public private(set) var pressed: Button?
    private var isHeld = false
    private var isDragging = false

    public init() {}

    /// The button drawn at `point`, going by where `frames` put each one.
    ///
    /// The buttons are drawn as capsules, Snooze and its arrow as the two ends of one, and so are the buttons that take
    /// and add a minute. The corners of a frame that its capsule rounds off show the banner, so a click there is none
    /// on the button.
    public static func button(at point: CGPoint, in frames: [Button: CGRect]) -> Button? {
        guard let (button, frame) = frames.first(where: { $0.value.contains(point) }) else { return nil }
        let halves: [Button] = switch button {
        case .snooze, .snoozeFor: [.snooze, .snoozeFor]
        case .removeMinute, .addMinute: [.removeMinute, .addMinute]
        case .stop: []
        }
        let capsule = halves.compactMap { frames[$0] }.reduce(frame) { $0.union($1) }
        // A capsule is every point within its radius of the line between the centers of its round ends.
        let radius = capsule.height / 2
        let nearest = CGPoint(x: min(max(point.x, capsule.minX + radius), capsule.maxX - radius), y: capsule.midY)
        return hypot(point.x - nearest.x, point.y - nearest.y) <= radius ? button : nil
    }

    /// The pointer moved to `point` on the banner, or off the banner, where there's no point.
    public mutating func moved(to point: CGPoint?, over frames: [Button: CGRect]) {
        isOver = point != nil || isHeld
        // A banner that's being dragged moves under the pointer, which is on whatever it grabbed.
        hovered = isDragging ? nil : point.flatMap { Self.button(at: $0, in: frames) }
    }

    /// A press began at `point`. It presses the button there, unless it's on one of the banner's resize handles, or
    /// comes before the pointer has moved onto the banner: the banner shows its phrase then, where a button will be.
    public mutating func pressBegan(at point: CGPoint, onResizeHandle: Bool, over frames: [Button: CGRect]) {
        pressed = isOver && !onResizeHandle ? Self.button(at: point, in: frames) : nil
        isHeld = true
        isDragging = false
        moved(to: point, over: frames)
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
        moved(to: point, over: frames)
        return clicked
    }
}
