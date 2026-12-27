import SolatCore
import SwiftUI

struct NotificationSettingsView: View {
    @Environment(PrayerAlertScheduler.self) private var scheduler
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var scheduler = scheduler
        Form {
            Section {
                Toggle("Prayer notifications", isOn: $scheduler.preferences.isEnabled)
                if scheduler.preferences.isEnabled, scheduler.authorization == .denied {
                    blockedWarning
                }
            } footer: {
                Text("Notifications are scheduled up to a week ahead, so they arrive even when Solat isn’t open.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Group {
                Section("Prayers") {
                    ForEach(Prayer.allCases, id: \.self) { prayer in
                        Toggle(isOn: isOn(prayer)) { Text(prayer.title) }
                    }
                }

                Section {
                    Picker("Remind me before", selection: $scheduler.preferences.reminderMinutes) {
                        Text("Off").tag(Int?.none)
                        ForEach(NotificationPreferences.reminderChoices, id: \.self) { minutes in
                            Text("\(minutes) minutes").tag(Int?.some(minutes))
                        }
                    }
                    Picker("Sound", selection: Binding(
                        get: { scheduler.preferences.sound == .adhan ? AlertSound.system : scheduler.preferences.sound
                        },
                        set: { scheduler.preferences.sound = $0 }
                    )) {
                        ForEach([AlertSound.system, .none]) { sound in
                            Text(sound.title).tag(sound)
                        }
                    }
                }
            }
            .disabled(!scheduler.preferences.isEnabled)
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var blockedWarning: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text("macOS is blocking notifications from Solat.")
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.yellow)
            }
            .font(.callout)
            Button("Open System Settings…") {
                let id = Bundle.main.bundleIdentifier ?? ""
                let pane = "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)"
                if let url = URL(string: pane) {
                    openURL(url)
                }
            }
        }
    }

    private func isOn(_ prayer: Prayer) -> Binding<Bool> {
        Binding {
            scheduler.preferences.prayers.contains(prayer)
        } set: { isOn in
            if isOn {
                scheduler.preferences.prayers.insert(prayer)
            } else {
                scheduler.preferences.prayers.remove(prayer)
            }
        }
    }
}

#Preview {
    NotificationSettingsView()
        .environment(PrayerAlertScheduler.preview())
        .frame(width: 480)
}
