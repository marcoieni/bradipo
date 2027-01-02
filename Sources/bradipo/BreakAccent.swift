import SwiftUI

extension Color {
    /// The cream of the sloth's face, which the text and the edges of the banner and the warning have too.
    static let cream = Color(red: 0.97, green: 0.96, blue: 0.89)
    /// The blue behind the sloth in the app icon, as in scripts/make-icon.swift. The sloth's face is cream, so it would
    /// fade into a cream circle.
    static let sky = Color(red: 142 / 255, green: 210 / 255, blue: 253 / 255)

    /// The color for AppKit, which draws the banner. It's the same in light and dark mode.
    var fixed: NSColor { NSColor(cgColor: resolve(in: EnvironmentValues()).cgColor) ?? .clear }
}

struct BreakAccent: RawRepresentable, Equatable {
    static let mistBlue = Self(rawValue: 0x92B4CA)
    /// The one chosen in the app's settings.
    static var saved: Self { Self(rawValue: UserDefaults.standard.integer(forKey: DefaultsKey.accentColor)) }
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
