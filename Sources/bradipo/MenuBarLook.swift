import AppKit
import BradipoCore

extension NSImage {
    /// The sloth that takes the countdown's place in the menu bar, at the size of its file. Nil without the image, as
    /// in a build run outside its app.
    static var menuBarSloth: NSImage? { NSImage(named: "MenuBarSloth.svg") }

    /// The height of a menu-bar icon.
    static let menuBarIconHeight: CGFloat = 18

    /// The image at the height of a menu-bar icon, drawn at `opacity`.
    func menuBarIcon(opacity: CGFloat) -> NSImage {
        let height = Self.menuBarIconHeight
        let size = NSSize(width: (height * self.size.width / self.size.height).rounded(), height: height)
        let icon = NSImage(size: size, flipped: false) { [self] bounds in
            draw(in: bounds, from: .zero, operation: .sourceOver, fraction: opacity)
            return true
        }
        icon.isTemplate = true
        return icon
    }

    /// `time`, such as "19:42", as the status item shows the countdown, in its font and at its size there. It's as tall
    /// as the sloth's icon, with the digits in the middle, so the two sit alike side by side. It's a template image, as
    /// the status item's are, so it takes the color of the text it stands for. The digits read from left to right in
    /// any language, as on the menu bar.
    ///
    /// It's made here rather than where it's shown, as AppKit draws an image on whichever thread asks for it, and a
    /// drawing handler made on the main actor would be isolated to it and trap anywhere else.
    static func menuBarCountdown(_ time: String) -> NSImage {
        let font = NSFont.menuBarCountdown
        let text = NSAttributedString(string: time, attributes: [.font: font])
        let size = NSSize(width: text.size().width.rounded(.up), height: menuBarIconHeight)
        let image = NSImage(size: size, flipped: false) { bounds in
            // From the baseline, so that the digits' height, rather than the line's, is centered. It's on a whole
            // point, as a 1× display would otherwise resample the digits, and they'd look blurred.
            let baseline = ((bounds.height - font.capHeight) / 2).rounded()
            text.draw(with: NSRect(x: 0, y: baseline, width: bounds.width, height: 0))
            return true
        }
        image.isTemplate = true
        return image
    }
}

extension NSFont {
    /// The countdown's font in the menu bar. Its digits are all as wide, so the status item keeps its width as they
    /// change.
    static var menuBarCountdown: NSFont { .monospacedSystemFont(ofSize: systemFontSize, weight: .regular) }
}
