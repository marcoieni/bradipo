import Foundation
import Observation

@Observable @MainActor
final class BorderGlowIntensity {
    var value = savedValue

    static var savedValue: Double {
        let saved = UserDefaults.standard.object(forKey: DefaultsKey.borderGlowIntensity) as? Double
        if let saved, saved.isFinite {
            return min(1, max(0, saved))
        } else {
            // 0.26 draws the original glow (opacity 0.52, 22 pt line, 12 pt blur).
            // The first half of the slider changes only its opacity.
            return 0.26
        }
    }

    var opacity: Double { min(1, value * 2) }
    private var spread: Double { max(0, value * 2 - 1) }
    var lineWidth: CGFloat { 22 + 234 * spread }
    var blurRadius: CGFloat { 12 + 32 * spread }
}
