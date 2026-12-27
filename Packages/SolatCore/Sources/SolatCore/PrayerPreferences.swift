import Foundation

/// How prayer times are produced: a published Malaysian timetable or an astronomical calculation.
public enum CalculationMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case jakim, waktuSolat
    case muslimWorldLeague, egyptian, karachi, northAmerica, singapore, ummAlQura

    public var id: Self {
        self
    }

    public static let publishedTimetables: [Self] = [.jakim, .waktuSolat]
    public static let calculated: [Self] = allCases.filter { !$0.usesPublishedTimetable }

    /// Published timetables come from a Malaysian provider and always use Malaysian time.
    public var usesPublishedTimetable: Bool {
        self == .jakim || self == .waktuSolat
    }
}

/// The juristic rule for the start of Asr. It applies only to calculated methods.
public enum AsrMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case standard, hanafi

    public var id: Self {
        self
    }
}

/// Everything needed to look up a schedule. Stored as JSON so new fields can be added with defaults.
public struct PrayerPreferences: Codable, Equatable, Sendable {
    public var location: PrayerLocation
    public var method: CalculationMethod
    public var asrMethod: AsrMethod

    public init(location: PrayerLocation, method: CalculationMethod, asrMethod: AsrMethod = .standard) {
        self.location = location
        self.method = method
        self.asrMethod = asrMethod
    }

    public static let `default` = Self(location: .kualaLumpur, method: .jakim)

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = Self.default
        location = try container.decodeIfPresent(PrayerLocation.self, forKey: .location) ?? fallback.location
        method = (try? container.decodeIfPresent(CalculationMethod.self, forKey: .method)) ?? fallback.method
        asrMethod = (try? container.decodeIfPresent(AsrMethod.self, forKey: .asrMethod)) ?? fallback.asrMethod
    }

    /// The time zone that defines "today" and in which times should be displayed.
    public var scheduleTimeZone: TimeZone {
        method.usesPublishedTimetable ? .malaysia : location.timeZone
    }

    public var prayerMethod: PrayerMethod {
        let preset: PrayerMethod = switch method {
        case .jakim: .eSolat
        case .waktuSolat: .waktuSolat
        case .muslimWorldLeague: .muslimWorldLeague
        case .egyptian: .egyptian
        case .karachi: .karachi
        case .northAmerica: .northAmerica
        case .singapore: .singapore
        case .ummAlQura: .ummAlQura
        }
        guard asrMethod == .hanafi, var settings = preset.calculationSettings else { return preset }
        settings.asrSchool = .hanafi
        return .custom(settings)
    }

    public func makePrayerTimes() throws -> PrayerTimes {
        try PrayerTimes(at: location.coordinates(), timeZone: location.timeZone, method: prayerMethod)
    }
}

public extension TimeZone {
    // Force-unwrapped because the identifier is a fixed IANA zone that ships with every OS release.
    // swiftlint:disable:next force_unwrapping
    static let malaysia = TimeZone(identifier: "Asia/Kuala_Lumpur")!
}
