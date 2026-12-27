import Foundation
import os

/// Persists ``PrayerPreferences`` between launches.
public protocol PreferencesStoring {
    func load() -> PrayerPreferences
    func save(_ preferences: PrayerPreferences)
}

public struct UserDefaultsPreferencesStore: PreferencesStoring {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "prayerPreferences") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> PrayerPreferences {
        guard let data = defaults.data(forKey: key) else { return .default }
        do {
            return try JSONDecoder().decode(PrayerPreferences.self, from: data)
        } catch {
            Logger.preferences.error("Discarding unreadable preferences: \(error.localizedDescription)")
            return .default
        }
    }

    public func save(_ preferences: PrayerPreferences) {
        do {
            try defaults.set(JSONEncoder().encode(preferences), forKey: key)
        } catch {
            Logger.preferences.error("Failed to save preferences: \(error.localizedDescription)")
        }
    }
}

/// Keeps preferences in memory, for previews and tests.
public final class InMemoryPreferencesStore: PreferencesStoring {
    public private(set) var saved: PrayerPreferences

    public init(_ preferences: PrayerPreferences = .default) {
        saved = preferences
    }

    public func load() -> PrayerPreferences {
        saved
    }

    public func save(_ preferences: PrayerPreferences) {
        saved = preferences
    }
}

extension Logger {
    static let preferences = Logger(subsystem: "com.faizmokh.Solat", category: "Preferences")
    static let schedule = Logger(subsystem: "com.faizmokh.Solat", category: "Schedule")
    static let notifications = Logger(subsystem: "com.faizmokh.Solat", category: "Notifications")
}
