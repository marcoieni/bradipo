import CoreGraphics
import Foundation

public struct BreakCardPlacement {
    public enum ResizeHandle: Sendable {
        case left, right, top, bottom, bottomLeft, bottomRight, topLeft, topRight

        // A zero component keeps that dimension fixed during an edge drag.
        fileprivate var direction: CGVector {
            switch self {
            case .left: CGVector(dx: -1, dy: 0)
            case .right: CGVector(dx: 1, dy: 0)
            case .top: CGVector(dx: 0, dy: 1)
            case .bottom: CGVector(dx: 0, dy: -1)
            case .bottomLeft: CGVector(dx: -1, dy: -1)
            case .bottomRight: CGVector(dx: 1, dy: -1)
            case .topLeft: CGVector(dx: -1, dy: 1)
            case .topRight: CGVector(dx: 1, dy: 1)
            }
        }
    }

    /// Where cards keep their placements. Tests keep theirs in memory, so they leave no preferences file behind.
    /// A class, because placements made from the same store see each other's saves.
    public protocol Store: AnyObject {
        func array(forKey defaultName: String) -> [Any]?
        func set(_ value: Any?, forKey defaultName: String)
        func removeObject(forKey defaultName: String)
        func dictionaryRepresentation() -> [String: Any]
    }

    /// The position as fractions of the available space, and the size as multiples of the card's natural size.
    private struct SavedPlacement {
        let position: CGPoint
        let scale: CGSize

        init?(_ value: Any?) {
            guard let values = value as? [Double], values.count == 4,
                  (0...1).contains(values[0]), (0...1).contains(values[1]),
                  values[2...].allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
            position = CGPoint(x: values[0], y: values[1])
            scale = CGSize(width: values[2], height: values[3])
        }
    }

    /// What a display's placement is saved under, followed by the display's identifier.
    public static let keyPrefix = "breakCardPlacement."
    private let defaults: any Store
    private let key: String
    private let visibleFrame: CGRect
    private let defaultSize: CGSize

    /// - Parameter cardSize: The card's natural size with what it says during this break.
    public init(displayID: String, visibleFrame: CGRect, cardSize: CGSize,
                defaults: any Store = UserDefaults.standard) {
        self.defaults = defaults
        key = Self.keyPrefix + displayID
        self.visibleFrame = visibleFrame
        defaultSize = cardSize
    }

    public static func resetAll(in defaults: any Store = UserDefaults.standard) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(keyPrefix) {
            defaults.removeObject(forKey: key)
        }
    }

    /// A drag back to the default removes the placement. Any saved one can be reset, even on a disconnected display.
    public static func canReset(in defaults: any Store = UserDefaults.standard) -> Bool {
        defaults.dictionaryRepresentation().contains(where: isSavedPlacement)
    }

    public static func isSavedPlacement(key: String, value: Any) -> Bool {
        key.hasPrefix(keyPrefix) && SavedPlacement(value) != nil
    }

    public var savedFrame: CGRect {
        frame(from: savedPlacement)
    }

    private var savedPlacement: SavedPlacement? {
        SavedPlacement(defaults.array(forKey: key))
    }

    private var defaultFrame: CGRect { frame(from: nil) }

    private func frame(from saved: SavedPlacement?) -> CGRect {
        let requested = saved.map { CGSize(width: defaultSize.width * $0.scale.width,
                                           height: defaultSize.height * $0.scale.height) } ?? defaultSize
        let size = constrainedSize(requested, maximum: visibleFrame.size)
        let travel = originRange(for: size)
        if let place = saved?.position {
            return CGRect(x: travel.minX + travel.width * place.x, y: travel.minY + travel.height * place.y,
                          width: size.width, height: size.height)
        }
        return CGRect(x: travel.midX.rounded(), y: min(travel.minY + 22, travel.maxY),
                      width: size.width, height: size.height)
    }

    private func isDefault(_ frame: CGRect) -> Bool {
        let original = defaultFrame
        // Restoring a normalized origin or size can introduce a small rounding error.
        return abs(frame.width - original.width) < 0.000001 && abs(frame.height - original.height) < 0.000001
            && abs(frame.minX - original.minX) < 0.000001 && abs(frame.minY - original.minY) < 0.000001
    }

    public func move(to origin: CGPoint) -> CGPoint {
        let size = savedFrame.size
        let travel = originRange(for: size)
        let x = min(max(origin.x, travel.minX), travel.maxX)
        let y = min(max(origin.y, travel.minY), travel.maxY)
        return save(CGRect(x: x, y: y, width: size.width, height: size.height)).origin
    }

    /// - Parameter frame: Where the card was when the drag started, as `savedFrame` gives it, rather than its window's
    ///   frame, which AppKit rounds to whole points. A length the drag doesn't change then stays exactly as saved.
    public func resize(_ frame: CGRect, from handle: ResizeHandle, by delta: CGVector) -> CGRect {
        let direction = handle.direction
        let movesLeft = direction.dx < 0
        let movesBottom = direction.dy < 0
        let anchorX = movesLeft ? frame.maxX : frame.minX
        let anchorY = movesBottom ? frame.maxY : frame.minY
        let maximum = CGSize(width: movesLeft ? anchorX - visibleFrame.minX : visibleFrame.maxX - anchorX,
                             height: movesBottom ? anchorY - visibleFrame.minY : visibleFrame.maxY - anchorY)
        let requested = CGSize(width: frame.width + direction.dx * delta.dx,
                               height: frame.height + direction.dy * delta.dy)
        let size = constrainedSize(requested, maximum: maximum)
        return save(CGRect(x: movesLeft ? anchorX - size.width : anchorX,
                           y: movesBottom ? anchorY - size.height : anchorY,
                           width: size.width, height: size.height))
    }

    /// Where the top of the menu of snooze lengths goes, which opens along the card's snooze button: just below the
    /// button, or just above it where the display has no room for the menu below. A card starts out at the bottom
    /// of its display, and a menu that AppKit moved up to fit there would cover the card.
    /// - Parameter button: Where the button is on screen.
    public func menuTop(by button: CGRect, menuHeight: CGFloat) -> CGFloat {
        let gap: CGFloat = 6
        let below = button.minY - gap
        return below - menuHeight >= visibleFrame.minY ? below : button.maxY + gap + menuHeight
    }

    private func constrainedSize(_ size: CGSize, maximum: CGSize) -> CGSize {
        // Keep the label readable when shrinking and the entire card reachable when enlarging.
        CGSize(width: min(maximum.width, max(defaultSize.width * 0.75, size.width)),
               height: min(maximum.height, max(defaultSize.height * 0.75, size.height)))
    }

    private func originRange(for size: CGSize) -> CGRect {
        CGRect(origin: visibleFrame.origin, size: CGSize(width: visibleFrame.width - size.width,
                                                        height: visibleFrame.height - size.height))
    }

    /// Saves where `frame` is and how much it stretches the card. Along an axis where `frame` is exactly as long as
    /// the saved placement shows the card, the scale stays: a card fitted to the screen shows less than its scale
    /// asks for. Along an axis with less than a point of room to move in, the saved place stays.
    private func save(_ frame: CGRect) -> CGRect {
        if isDefault(frame) {
            defaults.removeObject(forKey: key)
            return defaultFrame
        }
        let stored = savedPlacement
        let shown = self.frame(from: stored).size
        // Without a saved place, that's where a card starts out: centered, at the bottom.
        let place = stored?.position ?? CGPoint(x: 0.5, y: 0)
        let travel = originRange(for: frame.size)
        // Less than a point of room is no more than rounding errors, which would make any fraction of it.
        let x = travel.width >= 1 ? (frame.minX - travel.minX) / travel.width : place.x
        let y = travel.height >= 1 ? (frame.minY - travel.minY) / travel.height : place.y
        let widthScale = frame.width == shown.width || defaultSize.width == 0
            ? stored?.scale.width ?? 1 : frame.width / defaultSize.width
        let heightScale = frame.height == shown.height || defaultSize.height == 0
            ? stored?.scale.height ?? 1 : frame.height / defaultSize.height
        defaults.set([min(1, max(0, x)), min(1, max(0, y)), widthScale, heightScale], forKey: key)
        return frame
    }
}

extension UserDefaults: BreakCardPlacement.Store {}
