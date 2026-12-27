import Foundation

/// Looks up a day's or a month's schedules. Abstracted so the model can be tested without SolatKit's network
/// providers.
public protocol PrayerScheduleProviding: Sendable {
    func schedule(on date: LocalDate, preferences: PrayerPreferences, refresh: Bool) async throws -> PrayerSchedule
    func schedules(
        in month: LocalMonth,
        preferences: PrayerPreferences,
        refresh: Bool
    ) async throws -> [PrayerSchedule]
}

public struct SolatKitScheduleProvider: PrayerScheduleProviding {
    public init() {}

    public func schedule(
        on date: LocalDate,
        preferences: PrayerPreferences,
        refresh: Bool
    ) async throws -> PrayerSchedule {
        try await preferences.makePrayerTimes().schedule(on: date, refresh: refresh)
    }

    public func schedules(
        in month: LocalMonth,
        preferences: PrayerPreferences,
        refresh: Bool
    ) async throws -> [PrayerSchedule] {
        try await preferences.makePrayerTimes().schedules(in: month, refresh: refresh)
    }
}

/// Builds the snapshot the UI shows: today's schedule at the location and the next prayer.
public struct PrayerScheduleService: Sendable {
    let provider: any PrayerScheduleProviding

    public init(provider: any PrayerScheduleProviding = SolatKitScheduleProvider()) {
        self.provider = provider
    }

    public func snapshot(
        at now: Date,
        preferences: PrayerPreferences,
        refresh: Bool = false
    ) async throws -> PrayerSnapshot {
        let timeZone = preferences.scheduleTimeZone
        let today = try LocalDate(now, in: timeZone)
        let schedule = try await provider.schedule(on: today, preferences: preferences, refresh: refresh)
        if let next = schedule.nextPrayer(after: now) {
            // Before Fajr, last night's Isha is still in progress. Without it the snapshot is still usable.
            var previousIsha: Date?
            if now < schedule.fajr {
                let yesterday = try LocalDate(Self.midday(daysAfter: -1, from: now, in: timeZone), in: timeZone)
                previousIsha = try? await provider.schedule(on: yesterday, preferences: preferences, refresh: false)
                    .isha
            }
            return PrayerSnapshot(
                schedule: schedule,
                next: UpcomingPrayer(prayer: next.prayer, time: next.time),
                previousIsha: previousIsha
            )
        }

        // After Isha the next prayer is Fajr on the following civil day at the location.
        let tomorrow = try LocalDate(Self.middayTomorrow(after: now, in: timeZone), in: timeZone)
        let following = try await provider.schedule(on: tomorrow, preferences: preferences, refresh: false)
        return PrayerSnapshot(schedule: schedule, next: UpcomingPrayer(prayer: .fajr, time: following.fajr))
    }

    /// The schedule for the civil day `offset` days from today at the location, for browsing other days.
    public func schedule(
        daysFromToday offset: Int,
        at now: Date,
        preferences: PrayerPreferences
    ) async throws -> PrayerSchedule {
        let timeZone = preferences.scheduleTimeZone
        let day = try LocalDate(Self.midday(daysAfter: offset, from: now, in: timeZone), in: timeZone)
        return try await provider.schedule(on: day, preferences: preferences, refresh: false)
    }

    static func middayTomorrow(after instant: Date, in timeZone: TimeZone) -> Date {
        midday(daysAfter: 1, from: instant, in: timeZone)
    }

    /// Midday avoids landing on the wrong day when a daylight-saving transition shortens or lengthens a day.
    public static func midday(daysAfter offset: Int, from instant: Date, in timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfToday = calendar.startOfDay(for: instant)
        let day = calendar.date(byAdding: .day, value: offset, to: startOfToday)
            ?? instant.addingTimeInterval(86400 * Double(offset))
        return calendar.date(byAdding: .hour, value: 12, to: day) ?? day
    }
}
