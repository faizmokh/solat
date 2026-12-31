import SolatCore
import SwiftUI

/// The place the times are for, as a button at the bottom of a window. Its menu changes the place.
struct LocationMenu: View {
    @Environment(PrayerTimesModel.self) private var model
    @Environment(LocationUpdater.self) private var updater
    @Environment(\.openSettings) private var openSettings
    @AppStorage(DefaultsKey.settingsPane) private var settingsPane = SettingsPane.general
    /// Adds an icon and the JAKIM zone, where there is room for them. Without them the place is plain secondary text.
    var showsZone = false

    var body: some View {
        // The button hugs its name at the leading edge, and only truncates when the name can't fit.
        ViewThatFits(in: .horizontal) {
            styledMenu.fixedSize()
            styledMenu
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var styledMenu: some View {
        if showsZone {
            menu.buttonStyle(.accessoryBar)
        } else {
            menu.buttonStyle(.plain).menuIndicator(.hidden)
        }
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
            label
        }
        .menuStyle(.button)
        .help("Change Location")
        .accessibilityLabel(Text("Location"))
        .accessibilityValue(Text(verbatim: fullName))
    }

    @ViewBuilder private var label: some View {
        if showsZone {
            Label {
                name(fullName)
            } icon: {
                Image(systemName: updater.isLocating ? "location.magnifyingglass" : "location.circle.fill")
            }
            .labelStyle(.titleAndIcon)
        } else {
            name(shortName)
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.vertical, 3)
                .contentShape(.rect)
        }
    }

    private func name(_ name: String) -> some View {
        Text(verbatim: name)
            .lineLimit(1)
            .truncationMode(.tail)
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
