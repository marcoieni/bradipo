import AppKit
import BradipoCore

/// AppKit's segmented control that chooses what the menu bar shows at one of its moments (see
/// `MenuBarCountdown.Moment`): the sloth, or the countdown as it reads then. Each segment is a picture of the menu bar's
/// own, drawn as the status item draws it. SwiftUI's segmented picker gives VoiceOver no name for a segment that's only
/// a picture, and none for the picker either. Here VoiceOver reads the row's title for the control, and the name of
/// each picture for its segment.
///
/// The segments have no tooltips: AppKit would give each its tooltip as its help, which VoiceOver reads after the
/// segment's name, so it would say the name twice.
final class MenuBarMomentControl: NSSegmentedControl {
    private static let slothSegment = 0
    private static let countdownSegment = 1

    /// Whether the countdown's segment is the one selected, rather than the sloth's.
    var showsCountdown: Bool {
        get { selectedSegment == Self.countdownSegment }
        set { selectedSegment = newValue ? Self.countdownSegment : Self.slothSegment }
    }

    /// - Parameters:
    ///   - title: The title of the control's row.
    ///   - help: What VoiceOver reads after the control, such as why choosing in it can change the other moments.
    init(moment: MenuBarCountdown.Moment, title: String, help: String?) {
        super.init(frame: .zero)
        segmentCount = 2
        trackingMode = .selectOne
        // Without the sloth's image, as in a build run outside its app, its segment is empty, but VoiceOver still
        // reads its name.
        let sloth = NSImage.menuBarSloth?.menuBarIcon(opacity: 1)
            ?? NSImage(size: NSSize(width: NSImage.menuBarIconHeight, height: NSImage.menuBarIconHeight))
        sloth.accessibilityDescription = String(bradipo: "Sloth")
        setImage(sloth, forSegment: Self.slothSegment)
        let countdown = NSImage.menuBarCountdown(moment.sampleTime)
        countdown.accessibilityDescription = String(bradipo: "Countdown")
        setImage(countdown, forSegment: Self.countdownSegment)
        // Both segments are as wide as the widest countdown, with a margin, so the sloth's is no narrower and the
        // controls of the three moments line up, however wide their times are.
        let widest = NSImage.menuBarCountdown("00:00").size.width
        for segment in 0..<segmentCount {
            setWidth(widest + 16, forSegment: segment)
        }
        // The cell is what VoiceOver reads, rather than the control.
        cell?.setAccessibilityLabel(title)
        cell?.setAccessibilityHelp(help)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
