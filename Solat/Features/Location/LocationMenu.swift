import SolatCore
import SwiftUI

/// The place the times are for, as a button at the bottom of a window. Its menu changes the place.
struct LocationMenu: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(LocationUpdater.self) private var updater
    @Environment(\.openSettings) private var openSettings
    @AppStorage(DefaultsKey.settingsPane) private var settingsPane = SettingsPane.general
    /// Adds the JAKIM zone after the place, where there is room for both.
    var showsZone = false

    var body: some View {
        // The button hugs its name at the leading edge, and only truncates when the name can't fit.
        ViewThatFits(in: .horizontal) {
            menu.fixedSize()
            menu
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var menu: some View {
        Menu {
            Section {
                Button("Use Current Location", systemImage: "location") {
                    Task {
                        // Location Settings says what went wrong, and takes a place entered by hand.
                        if await !updater.useCurrentLocation(for: model) {
                            showLocationSettings()
                        }
                    }
                }
                .disabled(updater.isLocating)
                Button("Location Settings…", systemImage: "gearshape", action: showLocationSettings)
            } header: {
                Text(verbatim: fullName)
            }
        } label: {
            Label {
                Text(verbatim: showsZone ? fullName : shortName)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } icon: {
                Image(systemName: updater.isLocating ? "location.magnifyingglass" : "location.circle.fill")
            }
            .labelStyle(.titleAndIcon)
        }
        .menuStyle(.button)
        .buttonStyle(.accessoryBar)
        .help("Change Location")
        .accessibilityLabel(Text("Location"))
        .accessibilityValue(Text(verbatim: fullName))
    }

    private var fullName: String {
        let location = model.preferences.location
        return model.snapshot?.schedule.placeName(for: location) ?? location.name
    }

    private var shortName: String {
        let location = model.preferences.location
        return model.snapshot?.schedule.shortPlaceName(for: location) ?? location.name
    }

    private func showLocationSettings() {
        settingsPane = .location
        openSettings()
        NSApp.activate()
    }
}

#Preview {
    LocationMenu(showsZone: true)
        .padding()
        .environment(PrayerTimesModel.preview())
        .environment(LocationUpdater())
}
