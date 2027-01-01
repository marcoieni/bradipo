import SwiftUI

struct BreakAccent: RawRepresentable, Equatable {
    static let mistBlue = Self(rawValue: 0x92B4CA)
    let rawValue: Int

    init(rawValue: Int) {
        self.rawValue = (0...0xFFFFFF).contains(rawValue) ? rawValue : Self.mistBlue.rawValue
    }

    init?(color: NSColor) {
        guard let rgb = color.usingColorSpace(.sRGB) else { return nil }
        func byte(_ channel: CGFloat) -> Int {
            Int((min(1, max(0, channel)) * 255).rounded())
        }
        rawValue = byte(rgb.redComponent) << 16 | byte(rgb.greenComponent) << 8 | byte(rgb.blueComponent)
    }

    var color: NSColor {
        NSColor(srgbRed: CGFloat(rawValue >> 16) / 255,
                green: CGFloat((rawValue >> 8) & 0xFF) / 255,
                blue: CGFloat(rawValue & 0xFF) / 255, alpha: 1)
    }

    var glow: Color { Color(nsColor: color) }

    var background: Color {
        glow.mix(with: .black, by: self == .mistBlue ? 0.60 : 0.80)
    }

    /// What hides the screen during a break: dark enough to rest the eyes on, and lighter than the banner's background,
    /// so that the banner stands out on it.
    var cover: Color {
        glow.mix(with: .black, by: 0.50)
    }

    var divider: Color {
        glow.mix(with: .white, by: 0.40)
    }

    var countdown: Color {
        glow.mix(with: .white, by: 0.75)
    }

    /// The lighter shade that drains from the banner as a break runs. Over the background of a dark accent, which
    /// is nearly black, lightening the accent keeps the tide visible.
    var tide: Color {
        divider.opacity(0.26)
    }
}
