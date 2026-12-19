import AppKit
import Testing
@testable import bradipo

/// A regular app without having to bring one to the front of the Mac running the tests.
private final class RegularApp: NSRunningApplication, @unchecked Sendable {
    override var activationPolicy: NSApplication.ActivationPolicy { .regular }
}

@MainActor @Test func switchingAppsOnlyTicksWhileAppsCanHoldBreaks() {
    let workspace = NotificationCenter()
    let monitor = ActivityMonitor(workspace: workspace)
    var ticks = 0
    monitor.onChange = { ticks += 1 }
    func activate(_ app: RegularApp) {
        workspace.post(name: NSWorkspace.didActivateApplicationNotification, object: nil,
                       userInfo: [NSWorkspace.applicationUserInfoKey: app])
        // A link still needs to know where to return the keyboard.
        #expect(monitor.appInFront === app)
    }

    activate(RegularApp())
    #expect(ticks == 0)
    monitor.appsHoldingBreaks = ["example.game"]
    activate(RegularApp())
    #expect(ticks == 1)
    monitor.appsHoldingBreaks = []
    activate(RegularApp())
    #expect(ticks == 1)

    workspace.post(name: NSWorkspace.willSleepNotification, object: nil)
    #expect(ticks == 2)
}
