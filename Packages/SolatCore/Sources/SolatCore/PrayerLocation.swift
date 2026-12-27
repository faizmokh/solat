import Foundation

/// A place to show prayer times for, as saved in the user's preferences.
public struct PrayerLocation: Codable, Hashable, Sendable {
    public var name: String
    public var latitude: Double
    public var longitude: Double
    /// The IANA identifier of the location's time zone, used for calculated schedules.
    public var timeZoneIdentifier: String

    public init(name: String, latitude: Double, longitude: Double, timeZoneIdentifier: String) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    public var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? .current
    }

    /// Whether SolatKit accepts these coordinates and the time zone identifier is known.
    public var isValid: Bool {
        (try? coordinates()) != nil && TimeZone(identifier: timeZoneIdentifier) != nil
    }

    public func coordinates() throws -> Coordinates {
        try Coordinates(latitude: latitude, longitude: longitude)
    }
}

public extension PrayerLocation {
    static let kualaLumpur = PrayerLocation(
        name: "Kuala Lumpur",
        latitude: 3.1390,
        longitude: 101.6869,
        timeZoneIdentifier: "Asia/Kuala_Lumpur"
    )
}
