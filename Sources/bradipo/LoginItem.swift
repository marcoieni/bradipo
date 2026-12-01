import AppKit
import BradipoCore
import Observation
import ServiceManagement

@MainActor @Observable
final class LoginItem {
    private(set) var status: SMAppService.Status
    private let service = SMAppService.mainApp

    init() {
        status = service.status
    }

    /// A registration awaiting approval can still be enabled later in System Settings.
    var isRegistered: Bool { status == .enabled || status == .requiresApproval }

    /// The person can approve or remove the login item in System Settings while bradipo runs.
    func refresh() {
        status = service.status
    }

    func setEnabled(_ enabled: Bool) {
        // The switch can show a status older than a change made in System Settings.
        // Then the login item may already be as asked, and flipping it would do the opposite.
        refresh()
        defer { refresh() }
        do {
            guard enabled else {
                guard isRegistered else { return }
                try service.unregister()
                return
            }
            guard status != .enabled else { return }
            if status != .requiresApproval {
                try service.register()
            }
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = String(bradipo: "Couldn’t change Launch at Login")
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: String(bradipo: "OK"))
            alert.addButton(withTitle: String(bradipo: "Open Login Items…"))
            NSApp.activate()
            if alert.runModal() == .alertSecondButtonReturn {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
    }
}
