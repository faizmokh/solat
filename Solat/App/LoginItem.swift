import AppKit
import Observation
import ServiceManagement

/// Whether macOS opens Solat at login. The system owns this setting, and the user can also change it in
/// System Settings, so it is read from there and never saved.
@Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var failed = false

    /// On while waiting for approval too, since the user has asked for it.
    var isOn: Bool {
        status == .enabled || status == .requiresApproval
    }

    func setOn(_ isOn: Bool) {
        do {
            if isOn {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            failed = false
        } catch {
            // Registering also throws when the user has to approve it first, which the status explains better.
            failed = SMAppService.mainApp.status != .requiresApproval
        }
        refresh()
    }

    func refresh() {
        status = SMAppService.mainApp.status
    }
}

/// Keeps the timetable window closed when macOS opens Solat at login, leaving only the menu bar item.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_: Notification) {
        guard Self.wasOpenedAtLogin else { return }
        for window in NSApp.windows where window.identifier?.rawValue.hasPrefix(WindowID.main) == true {
            window.close()
        }
    }

    private static var wasOpenedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication)
        else { return false }
        let reason = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
        return reason == OSType(keyAELaunchedAsLogInItem)
    }
}
