import Foundation
import SolatCore

extension PrayerTimesModel {
    /// A model that calculates London times offline, for SwiftUI previews.
    static func preview() -> PrayerTimesModel {
        let london = PrayerLocation(name: "London", latitude: 51.5074, longitude: -0.1278,
                                    timeZoneIdentifier: "Europe/London")
        let store = InMemoryPreferencesStore(PrayerPreferences(location: london, method: .muslimWorldLeague))
        let model = PrayerTimesModel(store: store)
        model.start()
        return model
    }
}

extension PrayerAlertScheduler {
    /// A scheduler that never contacts the system, for SwiftUI previews.
    static func preview() -> PrayerAlertScheduler {
        PrayerAlertScheduler(
            model: .preview(),
            center: PreviewAlertCenter(),
            store: InMemoryNotificationPreferencesStore(NotificationPreferences(isEnabled: true))
        )
    }
}

private final class PreviewAlertCenter: PrayerAlertCenter {
    func authorization() async -> AlertAuthorization {
        .authorized
    }

    func requestAuthorization() async -> AlertAuthorization {
        .authorized
    }

    func removeAllPending() {}
    func replacePending(with _: [PrayerAlert], location _: PrayerLocation, sound _: AlertSound) async {}
}
