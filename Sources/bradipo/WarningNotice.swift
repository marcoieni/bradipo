import AppKit
import BradipoCore
import Observation
import SwiftUI

/// The notice of a break that's about to start: a pill at the top of every display that counts down to it, as
/// `BreakWarning` says when. It only tells, so clicks go through it, and there's nothing on it to press: + in the menu
/// puts the break off.
@MainActor
final class WarningNotice: NSObject {
    private var panels: [ReminderPanel] = []
    /// What the notice says. Nil while it's off the screen.
    private var countdown: WarningCountdown?
    private let defaults = UserDefaults.standard
    /// As for the glow and the banner: off until turned on, so people watching a screen share don't see the notice.
    private var sharingType: NSWindow.SharingType {
        defaults.bool(forKey: DefaultsKey.showBreaksInScreenSharing) ? .readOnly : .none
    }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    /// Shows the notice of `warning` for `timer` as it is now. Returns whether it came up, rather than counting on.
    func show(_ warning: BreakWarning, for timer: BreakTimer) -> Bool {
        let comesUp = countdown == nil
        if let countdown, countdown.warning == warning, countdown.timer.breakKind == timer.breakKind {
            countdown.timer = timer
            for panel in panels where panel.sharingType != sharingType { panel.sharingType = sharingType }
        } else {
            // The notice is measured once, as its digits keep their width. Settings can change the kind of break that's
            // next or the lead, which can give the minutes another digit, so the notice is made again then.
            countdown = WarningCountdown(warning: warning, timer: timer)
            makePanels(animated: comesUp && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        }
        return comesUp
    }

    func hide() {
        guard countdown != nil else { return }
        countdown = nil
        dismissPanels()
    }

    @objc private func displaysChanged() {
        makePanels(animated: false)
    }

    private func dismissPanels() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
    }

    private func makePanels(animated: Bool) {
        dismissPanels()
        guard let countdown else { return }
        panels = NSScreen.screens.map { makePanel(on: $0, countdown: countdown) }
        for panel in panels {
            panel.sharingType = sharingType
            panel.alphaValue = animated ? 0 : 1
            panel.orderFrontRegardless()
        }
        guard animated else { return }
        NSAnimationContext.runAnimationGroup { context in
            // As long as a break takes to come up.
            context.duration = 0.55
            panels.forEach { $0.animator().alphaValue = 1 }
        }
    }

    private func makePanel(on screen: NSScreen, countdown: WarningCountdown) -> ReminderPanel {
        let pill = WarningHostingView(rootView: WarningPill(countdown: countdown))
        let size = pill.fittingSize
        pill.sizingOptions = []
        // With the menu bar hidden, the visible frame can reach up beside the camera housing.
        let top = min(screen.visibleFrame.maxY, screen.frame.maxY - screen.safeAreaInsets.top)
        let frame = NSRect(x: (screen.visibleFrame.midX - size.width / 2).rounded(), y: top - 12 - size.height,
                           width: size.width, height: size.height)
        let panel = ReminderPanel(content: pill, frame: frame, receivesClicks: false)
        // Like the banner, it stands out from what's behind it.
        panel.hasShadow = true
        return panel
    }
}

@Observable @MainActor
private final class WarningCountdown {
    let warning: BreakWarning
    var timer: BreakTimer

    init(warning: BreakWarning, timer: BreakTimer) {
        self.warning = warning
        self.timer = timer
    }
}

/// Drawn as the banner is, at a smaller size.
private struct WarningPill: View {
    let countdown: WarningCountdown
    @AppStorage(DefaultsKey.accentColor) private var accent = BreakAccent.mistBlue

    var body: some View {
        HStack(spacing: 8) {
            if let sloth = NSImage(named: "Sloth.svg") {
                Image(nsImage: sloth)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 21, height: 21)
                    .frame(width: 24, height: 24)
                    .background(Color.sky, in: Circle())
            }
            Text(verbatim: countdown.warning.text(for: countdown.timer))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.cream)
        }
        .padding(.leading, 5)
        .padding(.trailing, 14)
        .frame(height: 34)
        .background(accent.background, in: Capsule())
        .overlay { Capsule().strokeBorder(Color.cream.opacity(0.24), lineWidth: 1) }
        .fixedSize()
        .accessibilityHidden(true)
    }
}

/// The notice is left out for VoiceOver, whose pointer goes through it as clicks do: VoiceOver reads the time left as
/// the notice comes up, and from the menu bar at any moment. A hosting view ignores `setAccessibilityElement(false)`,
/// so this overrides `isAccessibilityElement()` instead.
private final class WarningHostingView: NSHostingView<WarningPill> {
    override func isAccessibilityElement() -> Bool { false }
}
