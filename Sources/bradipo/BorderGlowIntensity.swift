import Foundation
import Observation

@Observable @MainActor
final class BorderGlowIntensity {
    /// Draws the original glow (opacity 0.52, 22 pt line, 12 pt blur).
    static let defaultValue = 0.26
    var value: Double

    init(savedIn defaults: UserDefaults = .standard) {
        value = Self.savedValue(in: defaults)
    }

    static func savedValue(in defaults: UserDefaults = .standard) -> Double {
        let saved = defaults.object(forKey: DefaultsKey.borderGlowIntensity) as? Double
        if let saved, saved.isFinite {
            return min(1, max(0, saved))
        } else {
            return defaultValue
        }
    }

    var opacity: Double { min(1, value * 2) }
    private var spread: Double { max(0, value * 2 - 1) }
    var lineWidth: CGFloat { 22 + 234 * spread }
    var blurRadius: CGFloat { 12 + 32 * spread }
}
