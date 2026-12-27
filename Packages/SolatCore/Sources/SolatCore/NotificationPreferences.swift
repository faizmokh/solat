import Foundation

/// The sound played when a prayer begins. Early reminders never play the adhan.
public enum AlertSound: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, adhan, none

    public var id: Self {
        self
    }
}

/// Which prayer notifications to send. Stored as JSON so new fields can be added with defaults.
public struct NotificationPreferences: Codable, Equatable, Sendable {
    public static let reminderChoices = [5, 10, 15, 30]

    public var isEnabled: Bool
    public var prayers: Set<Prayer>
    /// Minutes before each prayer to send an early reminder, or `nil` for none.
    public var reminderMinutes: Int?
    public var sound: AlertSound

    public init(
        isEnabled: Bool = false,
        prayers: Set<Prayer> = Set(Prayer.allCases),
        reminderMinutes: Int? = nil,
        sound: AlertSound = .system
    ) {
        self.isEnabled = isEnabled
        self.prayers = prayers
        self.reminderMinutes = reminderMinutes
        self.sound = sound
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, prayers, reminderMinutes, sound
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = Self()
        isEnabled = (try? container.decodeIfPresent(Bool.self, forKey: .isEnabled)) ?? fallback.isEnabled
        let names = try? container.decodeIfPresent([String].self, forKey: .prayers)
        prayers = names.map { Set($0.compactMap(Prayer.init(rawValue:))) } ?? fallback.prayers
        reminderMinutes = (try? container.decodeIfPresent(Int.self, forKey: .reminderMinutes))
            .flatMap { Self.reminderChoices.contains($0) ? $0 : nil }
        sound = (try? container.decodeIfPresent(AlertSound.self, forKey: .sound)) ?? fallback.sound
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(isEnabled, forKey: .isEnabled)
        try container.encode(prayers.map(\.rawValue).sorted(), forKey: .prayers)
        try container.encodeIfPresent(reminderMinutes, forKey: .reminderMinutes)
        try container.encode(sound, forKey: .sound)
    }
}

/// Persists ``NotificationPreferences`` between launches.
public protocol NotificationPreferencesStoring {
    func load() -> NotificationPreferences
    func save(_ preferences: NotificationPreferences)
}

public struct UserDefaultsNotificationPreferencesStore: NotificationPreferencesStoring {
    private let defaults: UserDefaults
    private let key = "notificationPreferences"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> NotificationPreferences {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(NotificationPreferences.self, from: $0) }
            ?? NotificationPreferences()
    }

    public func save(_ preferences: NotificationPreferences) {
        defaults.set(try? JSONEncoder().encode(preferences), forKey: key)
    }
}

/// Keeps notification preferences in memory, for previews and tests.
public final class InMemoryNotificationPreferencesStore: NotificationPreferencesStoring {
    public private(set) var saved: NotificationPreferences

    public init(_ preferences: NotificationPreferences = NotificationPreferences()) {
        saved = preferences
    }

    public func load() -> NotificationPreferences {
        saved
    }

    public func save(_ preferences: NotificationPreferences) {
        saved = preferences
    }
}
