import SolatCore
import SwiftUI

@main
struct SolatApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var model: PrayerTimesModel
    @State private var locationUpdater = LocationUpdater()
    @State private var alertCenter: SystemAlertCenter
    @State private var alertScheduler: PrayerAlertScheduler

    init() {
        #if !DEBUG
            UpdateButton.controller.startUpdater()
        #endif
        let model = PrayerTimesModel()
        let alertCenter = SystemAlertCenter()
        let alertScheduler = PrayerAlertScheduler(model: model, center: alertCenter)
        alertScheduler.start()
        model.start()
        _model = State(initialValue: model)
        _alertCenter = State(initialValue: alertCenter)
        _alertScheduler = State(initialValue: alertScheduler)
    }

    var body: some Scene {
        Window("Solat", id: WindowID.main) {
            TimetableView()
                .environment(model)
                .environment(locationUpdater)
                .prayerTimeFormat(for: model)
        }
        .windowResizability(.contentSize)
        .commands {
            PrayerCommands(model: model)
            #if !DEBUG
                CommandGroup(after: .appInfo) {
                    UpdateButton()
                }
            #endif
        }

        MenuBarExtra {
            MenuBarContentView()
                .environment(model)
                .environment(locationUpdater)
                .prayerTimeFormat(for: model)
        } label: {
            MenuBarLabel(model: model)
                .prayerTimeFormat(for: model)
                .opensTimetable(for: alertCenter)
                .replansAlerts(with: alertScheduler)
                .extendsNotch(with: model)
                .publishesSettings(of: model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
                .environment(alertScheduler)
                .environment(locationUpdater)
        }
    }
}

enum WindowID {
    static let main = "main"
}
