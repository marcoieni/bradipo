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

    /// Returns whether it opened Login Items in System Settings, which then takes the keyboard: to approve the login
    /// item, or because the person chose to after a failure.
    @discardableResult func setEnabled(_ enabled: Bool) -> Bool {
        // The switch can show a status older than a change made in System Settings.
        // Then the login item may already be as asked, and flipping it would do the opposite.
        refresh()
        defer { refresh() }
        do {
            guard enabled else {
                guard isRegistered else { return false }
                try service.unregister()
                return false
            }
            guard status != .enabled else { return false }
            if status != .requiresApproval {
                try service.register()
            }
            guard service.status == .requiresApproval else { return false }
            SMAppService.openSystemSettingsLoginItems()
            return true
        } catch {
            let alert = NSAlert()
            alert.messageText = String(bradipo: "Couldn’t change Launch at Login")
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: String(bradipo: "OK"))
            alert.addButton(withTitle: String(bradipo: "Open Login Items…"))
            NSApp.activate()
            guard alert.runModal() == .alertSecondButtonReturn else { return false }
            SMAppService.openSystemSettingsLoginItems()
            return true
        }
    }
}
