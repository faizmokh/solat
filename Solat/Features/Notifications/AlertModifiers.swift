import SolatCore
import SwiftUI

// These sit on the menu bar label because it is the one view that exists for as long as the app runs.

extension View {
    /// Opens the timetable when the user clicks a notification.
    func opensTimetable(for center: SystemAlertCenter) -> some View {
        modifier(OpenTimetableModifier(center: center))
    }

    /// Rewrites pending alerts when their text or the system permission may have changed.
    func replansAlerts(with scheduler: PrayerAlertScheduler) -> some View {
        modifier(ReplanAlertsModifier(scheduler: scheduler))
    }
}

private struct OpenTimetableModifier: ViewModifier {
    let center: SystemAlertCenter
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.onChange(of: center.openRequests) {
            openWindow(id: WindowID.main)
            NSApp.activate()
        }
    }
}

private struct ReplanAlertsModifier: ViewModifier {
    let scheduler: PrayerAlertScheduler
    @AppStorage(DefaultsKey.timeFormat) private var timeFormat = TimeFormat.system

    func body(content: Content) -> some View {
        content
            .onChange(of: timeFormat) { scheduler.replan() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                Task { await scheduler.refreshAuthorization() }
            }
    }
}
