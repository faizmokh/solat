import Foundation
@testable import SolatCore
import Testing

struct PrayerAlertPlannerTests {
    private let zone = Fixtures.london.timeZone

    private func schedules(from now: Date, provider: RecordingProvider = RecordingProvider()) async throws
        -> [PrayerSchedule] {
        try await PrayerScheduleService(provider: provider)
            .schedules(forDays: 7, from: now, preferences: Fixtures.londonPreferences)
    }

    @Test func plansNothingWhenOff() async throws {
        let alerts = try await PrayerAlertPlanner.alerts(
            for: schedules(from: Fixtures.londonNoon), preferences: NotificationPreferences(),
            after: Fixtures.londonNoon
        )
        #expect(alerts.isEmpty)
    }

    @Test func plansOnlyEnabledPrayersStillToCome() async throws {
        let now = Fixtures.londonNoon
        let preferences = NotificationPreferences(isEnabled: true, prayers: [.fajr, .asr])
        let alerts = try await PrayerAlertPlanner.alerts(
            for: schedules(from: now),
            preferences: preferences,
            after: now
        )

        // Today's Fajr has passed.
        #expect(alerts.count == 13)
        #expect(alerts.first?.prayer == .asr)
        #expect(alerts.allSatisfy { $0.fireDate > now && $0.expiry > $0.fireDate })
        #expect(Set(alerts.map(\.id)).count == alerts.count)
    }

    @Test func skipsAReminderWhoseMomentHasPassed() async throws {
        let schedules = try await schedules(from: Fixtures.londonNoon)
        let now = schedules[0].asr.addingTimeInterval(-300)
        let preferences = NotificationPreferences(isEnabled: true, prayers: [.asr], reminderMinutes: 10)
        let alerts = PrayerAlertPlanner.alerts(for: schedules, preferences: preferences, after: now)

        #expect(alerts.first?.kind == .start)
        #expect(alerts.first?.fireDate == schedules[0].asr)
        #expect(alerts[1].kind == .reminder(minutes: 10))
        #expect(alerts[1].fireDate == schedules[1].asr.addingTimeInterval(-600))
        #expect(alerts[1].expiry == schedules[1].asr)
    }

    @Test func keepsTheSoonestAlertsWithinTheLimit() async throws {
        let now = Fixtures.date(2026, 6, 15, 0, in: zone)
        let preferences = NotificationPreferences(isEnabled: true, reminderMinutes: 5)
        let alerts = try await PrayerAlertPlanner.alerts(
            for: schedules(from: now),
            preferences: preferences,
            after: now
        )

        #expect(alerts.count == 64)
        #expect(alerts.map(\.fireDate) == alerts.map(\.fireDate).sorted())
        #expect(alerts.last?.schedule.date.day == 21)
    }

    @Test func crossesTheYearAndKeepsAnUnpublishedMonthOut() async throws {
        let now = Fixtures.date(2026, 12, 29, 12, in: zone)
        let all = try await schedules(from: now)
        #expect(all.map(\.date.day) == [29, 30, 31, 1, 2, 3, 4])

        let january = try LocalMonth(year: 2027, month: 1)
        let partial = try await schedules(from: now, provider: RecordingProvider(unavailableMonths: [january]))
        #expect(partial.map(\.date.day) == [29, 30, 31])
    }
}

struct NotificationPreferencesTests {
    @Test func roundTrips() throws {
        let preferences = NotificationPreferences(
            isEnabled: true, prayers: [.fajr, .isha], reminderMinutes: 15, sound: .adhan
        )
        let data = try JSONEncoder().encode(preferences)
        let decoded = try JSONDecoder().decode(NotificationPreferences.self, from: data)
        #expect(decoded == preferences)
    }

    @Test func missingAndUnknownFieldsUseDefaults() throws {
        let data = Data(#"{"isEnabled":true,"sound":"gong","reminderMinutes":7}"#.utf8)
        let decoded = try JSONDecoder().decode(NotificationPreferences.self, from: data)
        #expect(decoded == NotificationPreferences(isEnabled: true))
    }
}

@MainActor
struct PrayerAlertSchedulerTests {
    @MainActor
    final class FakeCenter: PrayerAlertCenter {
        var pending: [PrayerAlert] = []
        var location: PrayerLocation?
        var requests = 0
        var answer = AlertAuthorization.authorized
        var status: AlertAuthorization?

        func authorization() async -> AlertAuthorization {
            status ?? answer
        }

        func requestAuthorization() async -> AlertAuthorization {
            requests += 1
            return answer
        }

        func removeAllPending() {
            pending = []
        }

        func replacePending(with alerts: [PrayerAlert], location: PrayerLocation, sound _: AlertSound) async {
            pending = alerts
            self.location = location
        }
    }

    /// Answers slowly for London, so a lookup can still be running when the location changes.
    struct SlowLondonProvider: PrayerScheduleProviding {
        func schedule(on date: LocalDate, preferences: PrayerPreferences, refresh _: Bool) async throws
            -> PrayerSchedule {
            try await preferences.makePrayerTimes().schedule(on: date)
        }

        func schedules(in month: LocalMonth, preferences: PrayerPreferences, refresh _: Bool) async throws
            -> [PrayerSchedule] {
            if preferences.location == Fixtures.london {
                // Ignores cancellation, like a download that has already finished.
                await Task.detached { try? await Task.sleep(for: .milliseconds(100)) }.value
            }
            return try await preferences.makePrayerTimes().schedules(in: month)
        }
    }

    private let center = FakeCenter()

    private func makeScheduler(
        provider: any PrayerScheduleProviding = RecordingProvider(),
        isEnabled: Bool = true
    ) -> (PrayerAlertScheduler, PrayerTimesModel) {
        let service = PrayerScheduleService(provider: provider)
        let model = PrayerTimesModel(
            service: service, store: InMemoryPreferencesStore(Fixtures.londonPreferences),
            now: { Fixtures.londonNoon }
        )
        let store = InMemoryNotificationPreferencesStore(NotificationPreferences(isEnabled: isEnabled))
        let scheduler = PrayerAlertScheduler(
            model: model, center: center, store: store, service: service, now: { Fixtures.londonNoon }
        )
        scheduler.start()
        return (scheduler, model)
    }

    @Test func plansAfterTheModelReloads() async {
        let (scheduler, model) = makeScheduler()
        await model.reload()
        await scheduler.waitForPlan()
        #expect(center.pending.count > 30)
        #expect(center.requests == 0)
    }

    @Test func turningOffWithdrawsAlerts() async {
        let (scheduler, model) = makeScheduler()
        await model.reload()
        await scheduler.waitForPlan()
        scheduler.preferences.isEnabled = false
        #expect(center.pending.isEmpty)
        await scheduler.waitForPlan()
        #expect(center.pending.isEmpty)
    }

    @Test(.timeLimit(.minutes(1))) func turningOnAsksForPermission() async throws {
        center.answer = .denied
        let (scheduler, _) = makeScheduler(isEnabled: false)
        scheduler.preferences.isEnabled = true
        while center.requests == 0 || scheduler.authorization != .denied {
            try await Task.sleep(for: .milliseconds(1))
        }
        #expect(center.requests == 1)
    }

    @Test func asksAgainWhenPermissionWasNeverAnswered() async {
        center.status = .notDetermined
        center.answer = .denied
        let (off, _) = makeScheduler(isEnabled: false)
        await off.refreshAuthorization()
        #expect(center.requests == 0)

        let (scheduler, _) = makeScheduler()
        await scheduler.refreshAuthorization()
        #expect(center.requests >= 1)
        #expect(scheduler.authorization == .denied)
    }

    @Test func aFailedLookupKeepsPendingAlerts() async throws {
        let failing = RecordingProvider(failure: PrayerTimesError.timetableUnavailable)
        let (scheduler, model) = makeScheduler(provider: failing)
        let schedules = try await PrayerScheduleService(provider: RecordingProvider())
            .schedules(forDays: 7, from: Fixtures.londonNoon, preferences: Fixtures.londonPreferences)
        center.pending = PrayerAlertPlanner.alerts(
            for: schedules, preferences: scheduler.preferences, after: Fixtures.londonNoon
        )
        let before = center.pending
        await model.reload()
        await scheduler.waitForPlan()
        #expect(!before.isEmpty)
        #expect(center.pending == before)

        // Alerts for another place would be wrong, so those go even though the new lookup fails.
        model.preferences.location = .kualaLumpur
        #expect(center.pending.isEmpty)
    }

    @Test(.timeLimit(.minutes(1))) func aSlowLookupForTheOldLocationIsDiscarded() async throws {
        let (scheduler, model) = makeScheduler(provider: SlowLondonProvider())
        await model.reload()
        model.preferences = PrayerPreferences(location: .kualaLumpur, method: .muslimWorldLeague)
        while center.pending.isEmpty {
            try await Task.sleep(for: .milliseconds(1))
        }
        // Give the slow London lookup time to finish, in case it would overwrite the new alerts.
        try await Task.sleep(for: .milliseconds(200))
        await scheduler.waitForPlan()
        #expect(center.location == .kualaLumpur)
        #expect(center.pending.allSatisfy { $0.schedule.timeZone == .malaysia })
    }
}
