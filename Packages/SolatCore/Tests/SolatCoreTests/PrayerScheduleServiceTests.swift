import Foundation
@testable import SolatCore
import Testing

struct PrayerScheduleServiceTests {
    private let zone = Fixtures.london.timeZone

    @Test func countdownRoundsUpAndStopsAtZero() {
        let time = Fixtures.date(2027, 1, 1, 6, in: zone)
        let next = UpcomingPrayer(prayer: .fajr, time: time)
        for (seconds, minutes) in [(25200, 420), (901, 16), (900, 15), (1, 1), (0, 0), (-1, 0)] {
            #expect(next.minutesRemaining(at: time.addingTimeInterval(-Double(seconds))) == minutes)
        }
    }

    @Test func nextPrayerIsLaterToday() async throws {
        let provider = RecordingProvider()
        let service = PrayerScheduleService(provider: provider)
        let noon = Fixtures.date(2026, 6, 15, 12, in: zone)

        let snapshot = try await service.snapshot(at: noon, preferences: Fixtures.londonPreferences)

        #expect(try snapshot.schedule.date == LocalDate(year: 2026, month: 6, day: 15))
        #expect(snapshot.next.prayer == .dhuhr || snapshot.next.prayer == .asr)
        #expect(snapshot.next.time > noon)
        #expect(await provider.requests.count == 1)
    }

    @Test func afterIshaTheNextPrayerIsTomorrowsFajr() async throws {
        let provider = RecordingProvider()
        let service = PrayerScheduleService(provider: provider)
        let lateNight = Fixtures.date(2026, 12, 31, 23, 50, in: zone)

        let snapshot = try await service.snapshot(at: lateNight, preferences: Fixtures.londonPreferences, refresh: true)

        #expect(try snapshot.schedule.date == LocalDate(year: 2026, month: 12, day: 31))
        #expect(snapshot.next.prayer == .fajr)
        #expect(snapshot.next.time > lateNight)
        #expect(snapshot.next.time < lateNight.addingTimeInterval(12 * 3600))

        // Tomorrow crosses into a new year, and only today's lookup honours the refresh request.
        let requests = await provider.requests
        #expect(try requests.map(\.date) == [
            LocalDate(year: 2026, month: 12, day: 31),
            LocalDate(year: 2027, month: 1, day: 1)
        ])
        #expect(requests.map(\.refresh) == [true, false])
    }

    @Test func beforeFajrLastNightsIshaIsInProgress() async throws {
        let provider = RecordingProvider()
        let service = PrayerScheduleService(provider: provider)
        let night = Fixtures.date(2027, 1, 1, 1, 30, in: zone)

        let snapshot = try await service.snapshot(at: night, preferences: Fixtures.londonPreferences)

        #expect(snapshot.next.prayer == .fajr)
        let isha = try #require(snapshot.previousIsha)
        #expect(snapshot.overnightIsha(at: night) == isha)
        #expect(snapshot.overnightIsha(at: snapshot.schedule.fajr) == nil)
        #expect(snapshot.currentSlot(at: night) == nil)

        // Yesterday crosses back into the old year and is never refreshed.
        let requests = await provider.requests
        #expect(try requests.map(\.date) == [
            LocalDate(year: 2027, month: 1, day: 1),
            LocalDate(year: 2026, month: 12, day: 31)
        ])
        #expect(requests.map(\.refresh) == [false, false])
    }

    @Test func afterFajrThereIsNoOvernightIsha() async throws {
        let provider = RecordingProvider()
        let service = PrayerScheduleService(provider: provider)
        let noon = Fixtures.date(2026, 6, 15, 12, in: zone)

        let snapshot = try await service.snapshot(at: noon, preferences: Fixtures.londonPreferences)

        #expect(snapshot.previousIsha == nil)
        #expect(snapshot.overnightIsha(at: noon) == nil)
    }

    @Test func middayTomorrowSurvivesDaylightSavingChange() throws {
        // Clocks go back in London on 25 October 2026, making that day 25 hours long.
        let beforeChange = Fixtures.date(2026, 10, 24, 23, 30, in: zone)
        let tomorrow = PrayerScheduleService.middayTomorrow(after: beforeChange, in: zone)
        #expect(try LocalDate(tomorrow, in: zone) == LocalDate(year: 2026, month: 10, day: 25))
    }

    @Test func currentSlotEndsFajrAtSunrise() async throws {
        let service = PrayerScheduleService(provider: RecordingProvider())
        let morning = Fixtures.date(2026, 6, 15, 3, in: zone)
        let snapshot = try await service.snapshot(at: morning, preferences: Fixtures.londonPreferences)
        let schedule = snapshot.schedule

        #expect(snapshot.currentSlot(at: schedule.fajr.addingTimeInterval(-60)) == nil)
        #expect(snapshot.currentSlot(at: schedule.fajr) == .fajr)
        #expect(snapshot.currentSlot(at: schedule.sunrise) == nil)
        #expect(snapshot.currentSlot(at: schedule.asr) == .asr)
        #expect(snapshot.latestSlot(at: schedule.fajr.addingTimeInterval(-1)) == .isha)
        for entry in snapshot.entries {
            #expect(snapshot.latestSlot(at: entry.time) == entry.slot)
        }
        #expect(snapshot.entries.map(\.slot) == TimeSlot.allCases)
        #expect(snapshot.entries.first { $0.slot == .sunrise }?.time == schedule.sunrise)
    }

    @Test func scheduleForAnotherDayLooksUpThatCivilDay() async throws {
        let provider = RecordingProvider()
        let service = PrayerScheduleService(provider: provider)
        let late = Fixtures.date(2026, 6, 15, 23, 30, in: zone)
        let tomorrow = try await service.schedule(daysFromToday: 1, at: late, preferences: Fixtures.londonPreferences)
        let yesterday = try await service.schedule(daysFromToday: -1, at: late, preferences: Fixtures.londonPreferences)
        #expect(try tomorrow.date == LocalDate(year: 2026, month: 6, day: 16))
        #expect(try yesterday.date == LocalDate(year: 2026, month: 6, day: 14))
        #expect(await provider.requests.allSatisfy { !$0.refresh })
    }
}
