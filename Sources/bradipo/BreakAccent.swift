import SwiftUI

struct BreakAccent: RawRepresentable, Equatable {
    static let mistBlue = Self(rawValue: 0x92B4CA)
    /// Keep the original banner shades for people who saved the former green accent.
    private static let green = Self(rawValue: 0x85C7AD)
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
        if self == .green { return Color(red: 0.12, green: 0.19, blue: 0.16) }
        return glow.mix(with: .black, by: self == .mistBlue ? 0.60 : 0.80)
    }

    var divider: Color {
        self == .green ? Color(red: 0.63, green: 0.78, blue: 0.61) : glow.mix(with: .white, by: 0.40)
    }

    var countdown: Color {
        self == .green ? Color(red: 0.80, green: 0.87, blue: 0.71) : glow.mix(with: .white, by: 0.75)
    }

    /// The lighter shade that drains from the banner as a break runs. Over the background of a dark accent, which
    /// is nearly black, the accent itself wouldn't show, so another accent than the green is lightened first, as it
    /// is for the divider.
    var tide: Color {
        (self == .green ? glow : divider).opacity(0.26)
    }
}
