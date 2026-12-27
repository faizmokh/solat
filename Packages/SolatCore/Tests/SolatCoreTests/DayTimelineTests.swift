import Foundation
@testable import SolatCore
import Testing

struct DayTimelineTests {
    private let zone = Fixtures.london.timeZone

    private func snapshot(at instant: Date) async throws -> PrayerSnapshot {
        let service = PrayerScheduleService(provider: RecordingProvider())
        return try await service.snapshot(at: instant, preferences: Fixtures.londonPreferences)
    }

    @Test func theDayRunsFromFajrToIsha() async throws {
        let snapshot = try await snapshot(at: Fixtures.londonNoon)
        let schedule = snapshot.schedule
        let timeline = DayTimeline(snapshot: snapshot, at: Fixtures.londonNoon)
        let middle = schedule.fajr.addingTimeInterval(schedule.isha.timeIntervalSince(schedule.fajr) / 2)

        #expect(!timeline.isNight)
        #expect(timeline.entries.map(\.slot) == TimeSlot.allCases)
        #expect(abs(timeline.position(of: middle) - 0.5) < 0.0001)
        #expect(timeline.position(of: schedule.fajr.addingTimeInterval(-60)) == 0)
        #expect(timeline.position(of: schedule.isha.addingTimeInterval(60)) == 1)

        let positions = timeline.entries.map { timeline.position(of: $0.time) }
        #expect(positions.first == 0)
        #expect(positions.last == 1)
        #expect(positions == positions.sorted())
        #expect(Set(positions).count == positions.count)
    }

    /// Both sides of midnight show the same night, though each has another civil day's schedule.
    @Test func theNightRunsFromIshaToTheNextFajr() async throws {
        let late = Fixtures.date(2026, 12, 31, 23, 30, in: zone)
        let early = Fixtures.date(2027, 1, 1, 1, 30, in: zone)
        let before = try await DayTimeline(snapshot: snapshot(at: late), at: late)
        let after = try await DayTimeline(snapshot: snapshot(at: early), at: early)

        #expect(before.isNight)
        #expect(before.entries.map(\.slot) == [.isha, .fajr])
        #expect(before == after)
        #expect(before.position(of: late) > 0)
        #expect(before.position(of: late) < after.position(of: early))
        #expect(after.position(of: early) < 1)
    }

    @Test func theLineChangesAtIshaAndFajr() async throws {
        let night = Fixtures.date(2027, 1, 1, 1, 30, in: zone)
        let snapshot = try await snapshot(at: night)
        let fajr = snapshot.schedule.fajr
        #expect(DayTimeline(snapshot: snapshot, at: fajr.addingTimeInterval(-1)).isNight)
        #expect(!DayTimeline(snapshot: snapshot, at: fajr).isNight)

        let evening = try await self.snapshot(at: snapshot.schedule.isha)
        #expect(!DayTimeline(snapshot: evening, at: evening.schedule.isha.addingTimeInterval(-1)).isNight)
        #expect(DayTimeline(snapshot: evening, at: evening.schedule.isha).isNight)
    }

    @Test func prayerHasJustBegunForOneMinute() {
        let next = UpcomingPrayer(prayer: .asr, time: Fixtures.londonNoon)
        for (seconds, expected) in [(-1.0, false), (0, true), (59, true), (60, false), (3600, false)] {
            #expect(next.hasJustBegun(at: next.time.addingTimeInterval(seconds)) == expected)
        }
    }
}
