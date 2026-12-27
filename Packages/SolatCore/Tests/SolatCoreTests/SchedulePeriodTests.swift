import Foundation
@testable import SolatCore
import Testing

struct SchedulePeriodTests {
    private let zone = Fixtures.london.timeZone
    private let monday = 2

    @Test func weekStartsOnTheGivenWeekdayAndCrossesTheYear() async throws {
        let provider = RecordingProvider()
        let service = PrayerScheduleService(provider: provider)
        // Wednesday 30 December 2026.
        let now = Fixtures.date(2026, 12, 30, 23, 30, in: zone)

        let week = try await service.schedules(
            for: .week, offset: 0, at: now, preferences: Fixtures.londonPreferences, firstWeekday: monday
        )

        #expect(try week.dates.first == LocalDate(year: 2026, month: 12, day: 28))
        #expect(try week.dates.last == LocalDate(year: 2027, month: 1, day: 3))
        #expect(week.schedules.map(\.date) == week.dates)
        #expect(try await provider.monthRequests == [
            LocalMonth(year: 2026, month: 12), LocalMonth(year: 2027, month: 1)
        ])

        let sundayWeek = try PrayerScheduleService.dates(in: .week, offset: 1, from: now, in: zone, firstWeekday: 1)
        #expect(try sundayWeek.first == LocalDate(year: 2027, month: 1, day: 3))
        #expect(sundayWeek.count == 7)
    }

    @Test func monthHasEveryDayEvenAcrossDaylightSaving() async throws {
        let service = PrayerScheduleService(provider: RecordingProvider())
        // Clocks go back in London on 25 October 2026.
        let now = Fixtures.date(2026, 9, 30, 12, in: zone)

        let month = try await service.schedules(
            for: .month, offset: 1, at: now, preferences: Fixtures.londonPreferences, firstWeekday: monday
        )

        #expect(month.dates.count == 31)
        #expect(Set(month.dates.map(\.month)) == [10])
        #expect(month.schedules.count == 31)
        #expect(try month.schedule(on: LocalDate(year: 2026, month: 10, day: 25))?.date.day == 25)
    }

    @Test func weekKeepsTheDaysOfTheMonthThatLoaded() async throws {
        let january = try LocalMonth(year: 2027, month: 1)
        let service = PrayerScheduleService(provider: RecordingProvider(unavailableMonths: [january]))
        let now = Fixtures.date(2026, 12, 30, 12, in: zone)

        let week = try await service.schedules(
            for: .week, offset: 0, at: now, preferences: Fixtures.londonPreferences, firstWeekday: monday
        )
        #expect(week.dates.count == 7)
        #expect(week.schedules.map(\.date.day) == [28, 29, 30, 31])

        await #expect(throws: PrayerTimesError.timetableUnavailable) {
            try await service.schedules(
                for: .month, offset: 1, at: now, preferences: Fixtures.londonPreferences, firstWeekday: monday
            )
        }
    }

    @Test func offsetFindsThePeriodContainingADate() throws {
        let now = Fixtures.date(2026, 12, 9, 12, in: zone)
        let newYear = try LocalDate(year: 2027, month: 1, day: 1)
        let lastMonth = try LocalDate(year: 2026, month: 11, day: 30)

        func offset(_ date: LocalDate, _ period: SchedulePeriod) -> Int {
            PrayerScheduleService.offset(of: date, for: period, from: now, in: zone, firstWeekday: monday)
        }
        #expect(offset(newYear, .month) == 1)
        #expect(offset(newYear, .week) == 3)
        #expect(offset(lastMonth, .month) == -1)
        #expect(offset(lastMonth, .week) == -1)
        #expect(try offset(LocalDate(year: 2026, month: 12, day: 13), .week) == 0)
        #expect(try lastMonth.isBefore(newYear) && !newYear.isBefore(newYear))
    }
}
