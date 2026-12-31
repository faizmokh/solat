import SolatCore
import SwiftUI

enum SettingsPane: String {
    case general, notifications, location, advanced
}

struct SettingsView: View {
    @AppStorage(DefaultsKey.settingsPane) private var pane = SettingsPane.general

    var body: some View {
        TabView(selection: $pane) {
            Tab("General", systemImage: "gearshape", value: SettingsPane.general) {
                GeneralSettingsView()
            }
            Tab("Notifications", systemImage: "bell.badge", value: SettingsPane.notifications) {
                NotificationSettingsView()
            }
            Tab("Location", systemImage: "location", value: SettingsPane.location) {
                LocationSettingsView()
            }
            Tab("Advanced", systemImage: "gearshape.2", value: SettingsPane.advanced) {
                AdvancedSettingsView()
            }
        }
        // Each pane is as tall as its form, so the window fits it without scrolling or empty space.
        .frame(width: 480)
    }
}

#Preview {
    SettingsView()
        .environment(PrayerTimesModel.preview())
        .environment(LocationUpdater())
        .environment(PrayerAlertScheduler.preview())
}
