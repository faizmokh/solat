import Foundation

/// The settings the command-line tool needs to show the same times as the app.
public struct SharedSettings: Codable, Equatable, Sendable {
    public var preferences: PrayerPreferences
    public var timeFormat: TimeFormat

    public init(preferences: PrayerPreferences, timeFormat: TimeFormat) {
        self.preferences = preferences
        self.timeFormat = timeFormat
    }
}

/// A copy of the app's settings in its app group, where the command-line tool can read them.
///
/// The app keeps its own settings in its sandbox and only publishes this copy. An ad-hoc signed debug build can't
/// rely on the group, and this way it still keeps its settings.
public struct SharedSettingsStore {
    /// Matches `com.apple.security.application-groups` in both entitlements files.
    public static let appGroup = "96ZJY6AYCD.com.faizmokh.Solat"

    private let defaults: UserDefaults
    private let key = "sharedSettings"

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public init?() {
        guard let defaults = UserDefaults(suiteName: Self.appGroup) else { return nil }
        self.init(defaults: defaults)
    }

    /// The published settings, or `nil` when the app hasn't published any yet. Unreadable settings throw, because
    /// falling back to the default location would show another place's times.
    public func load() throws -> SharedSettings? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try JSONDecoder().decode(SharedSettings.self, from: data)
    }

    public func save(_ settings: SharedSettings) throws {
        try defaults.set(JSONEncoder().encode(settings), forKey: key)
    }
}
