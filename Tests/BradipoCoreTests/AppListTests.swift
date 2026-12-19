import AppKit
import BradipoCore
import SwiftUI
import Testing
@testable import bradipo

/// The native switch moves on a click even when SwiftUI still reports its old value to accessibility.
private struct ReportingSwitch: ToggleStyle {
    let report: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .onChange(of: configuration.isOn, initial: true) { report(configuration.isOn) }
    }
}

@MainActor private func firstSwitch(in view: NSView) -> NSSwitch? {
    view as? NSSwitch ?? view.subviews.lazy.compactMap(firstSwitch(in:)).first
}

@MainActor @Test(arguments: [Setting.appsHoldingBreaks, .ignoredApps])
func anAppSwitchReportsItsNewValueWithoutReadingTheListAgain(setting: Setting) throws {
    _ = NSApplication.shared
    let app = NamedApp(id: "example.game", name: "Game")
    let selected = [app.id: app.name]
    let initiallyOn = setting == .ignoredApps
    // Like the host's binding, saving the choice doesn't itself notify SwiftUI.
    var saved = initiallyOn ? selected : [:]
    var reported: Bool?
    var reads = 0
    let list = AppList(setting: setting, chosen: Binding { saved } set: { saved = $0 }, readCandidates: {
        reads += 1
        return [app]
    })
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 240), styleMask: [.titled],
                          backing: .buffered, defer: false)
    let view = NSHostingView(rootView: Form {
        list.toggleStyle(ReportingSwitch { reported = $0 })
    }.formStyle(.grouped))
    window.contentView = view
    view.layoutSubtreeIfNeeded()
    let button = try #require(firstSwitch(in: view))
    #expect(reported == initiallyOn)
    let initialReads = reads
    for on in [!initiallyOn, initiallyOn] {
        button.performClick(nil)
        view.layoutSubtreeIfNeeded()
        #expect(saved == (on ? selected : [:]))
        #expect(reported == on)
        #expect(reads == initialReads)
    }
}
