import ServiceManagement
import SolatCore
import SwiftUI

struct GeneralSettingsView: View {
    @Environment(PrayerTimesModel.self) private var model
    @AppStorage(DefaultsKey.timeFormat) private var timeFormat = TimeFormat.system
    @AppStorage(DefaultsKey.showsHijriDate) private var showsHijriDate = false

    @AppStorage(DefaultsKey.menuBarDisplay) private var display = MenuBarDisplay.standard
    @AppStorage(DefaultsKey.countdownThreshold) private var threshold = 15
    @AppStorage(DefaultsKey.showsInNotch) private var showsInNotch = false

    @State private var loginItem = LoginItem()

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Picker("Prayer times", selection: $model.preferences.method) {
                    Section("Malaysia") {
                        ForEach(CalculationMethod.publishedTimetables) { method in
                            Text(method.title).tag(method)
                        }
                    }
                    Section("Calculated") {
                        ForEach(CalculationMethod.calculated) { method in
                            Text(method.title).tag(method)
                        }
                    }
                }

                if !model.preferences.method.usesPublishedTimetable {
                    Picker("Asr", selection: $model.preferences.asrMethod) {
                        ForEach(AsrMethod.allCases) { method in
                            Text(method.title).tag(method)
                        }
                    }
                }
            } footer: {
                Text(model.preferences.method.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section("Menu Bar") {
                Picker("Show", selection: $display) {
                    ForEach(MenuBarDisplay.allCases, id: \.self) { style in
                        Text(style.title).tag(style)
                    }
                }
                if display == .adaptive {
                    Picker("Switch to countdown", selection: $threshold) {
                        ForEach([5, 10, 15, 30, 60], id: \.self) { minutes in
                            Text("\(minutes) minutes before prayer").tag(minutes)
                        }
                    }
                }
            }

            Section {
                Toggle("Show in the notch", isOn: $showsInNotch)
            } header: {
                Text("Notch")
            } footer: {
                Text("""
                On a MacBook with a notch, the next prayer appears around it. Point to it to see the day’s times. \
                The menu bar item stays.
                """)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Picker("Time format", selection: $timeFormat) {
                    ForEach(TimeFormat.allCases) { format in
                        Text(format.title).tag(format)
                    }
                }
                Toggle("Show Hijri date", isOn: $showsHijriDate)
            } header: {
                Text("Display")
            } footer: {
                Text("The Hijri date is shown beside each day when the timetable publishes it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            loginSection
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { loginItem.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            loginItem.refresh()
        }
    }

    private var loginSection: some View {
        Section {
            Toggle("Open at login", isOn: Binding { loginItem.isOn } set: { loginItem.setOn($0) })
            if loginItem.status == .requiresApproval {
                loginWarning("Allow Solat in System Settings to open it at login.")
            } else if loginItem.failed {
                loginWarning("macOS couldn’t change this setting. Try it in System Settings.")
            }
        } header: {
            Text("Startup")
        } footer: {
            Text("Solat opens in the menu bar only, and keeps the coming week’s notifications scheduled.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func loginWarning(_ message: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(message)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.yellow)
            }
            .font(.callout)
            Button("Open System Settings…") {
                SMAppService.openSystemSettingsLoginItems()
            }
        }
    }
}
