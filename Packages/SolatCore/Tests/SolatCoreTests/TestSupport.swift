import Foundation
@testable import SolatCore

enum Fixtures {
    static let london = PrayerLocation(
        name: "London",
        latitude: 51.5074,
        longitude: -0.1278,
        timeZoneIdentifier: "Europe/London"
    )

    static let londonPreferences = PrayerPreferences(location: london, method: .muslimWorldLeague)

    static let londonNoon = date(2026, 6, 15, 12, in: london.timeZone)

    /// An instant expressed as wall-clock time in the given zone.
    static func date(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0,
        in timeZone: TimeZone
    ) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        guard let date = calendar.date(from: components) else { fatalError("Invalid test date") }
        return date
    }
}

/// Records lookups and delegates to SolatKit's offline calculator.
actor RecordingProvider: PrayerScheduleProviding {
    private(set) var requests: [(date: LocalDate, refresh: Bool)] = []
    private(set) var monthRequests: [LocalMonth] = []
    private let failure: (any Error)?
    private let unavailableMonths: Set<LocalMonth>

    init(failure: (any Error)? = nil, unavailableMonths: Set<LocalMonth> = []) {
        self.failure = failure
        self.unavailableMonths = unavailableMonths
    }

    func schedule(on date: LocalDate, preferences: PrayerPreferences, refresh: Bool) async throws -> PrayerSchedule {
        requests.append((date, refresh))
        if let failure {
            throw failure
        }
        return try await preferences.makePrayerTimes().schedule(on: date)
    }

    func schedules(
        in month: LocalMonth,
        preferences: PrayerPreferences,
        refresh _: Bool
    ) async throws -> [PrayerSchedule] {
        monthRequests.append(month)
        if let failure {
            throw failure
        }
        if unavailableMonths.contains(month) {
            throw PrayerTimesError.timetableUnavailable
        }
        return try await preferences.makePrayerTimes().schedules(in: month)
    }
}
