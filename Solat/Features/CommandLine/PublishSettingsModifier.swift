import os
import SolatCore
import SwiftUI

extension View {
    /// Keeps the command-line tool's copy of the settings current, starting at launch. Use it on the menu bar label,
    /// which exists for as long as the app runs.
    func publishesSettings(of model: PrayerTimesModel) -> some View {
        modifier(PublishSettingsModifier(model: model))
    }
}

private struct PublishSettingsModifier: ViewModifier {
    let model: PrayerTimesModel
    @AppStorage(DefaultsKey.timeFormat) private var timeFormat = TimeFormat.system

    private var settings: SharedSettings {
        SharedSettings(preferences: model.preferences, timeFormat: timeFormat)
    }

    func body(content: Content) -> some View {
        content.onChange(of: settings, initial: true) { _, settings in
            do {
                try SharedSettingsStore()?.save(settings)
            } catch {
                Logger(subsystem: "com.faizmokh.Solat", category: "CommandLine")
                    .error("Failed to publish settings: \(error.localizedDescription)")
            }
        }
    }
}
