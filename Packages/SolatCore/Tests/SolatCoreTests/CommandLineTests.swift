import Foundation
@testable import SolatCore
import Testing

struct CommandLineTests {
    private let zone = Fixtures.london.timeZone

    @Test func parsesCommandsAndOptions() throws {
        #expect(try CommandLineRequest(arguments: ["next"]) == .report(.next, json: false))
        #expect(try CommandLineRequest(arguments: ["--json", "month"]) == .report(.month, json: true))
        #expect(try CommandLineRequest(arguments: ["today", "--help"]) == .help)
    }

    @Test(arguments: [([], nil), (["--json"], nil), (["later"], "later"), (["next", "today"], "today")])
    func rejectsOtherArguments(arguments: [String], culprit: String?) {
        #expect(throws: CommandLineRequest.UsageError(argument: culprit)) {
            try CommandLineRequest(arguments: arguments)
        }
    }

    @Test func nextAfterIshaIsTomorrowInThePlacesTimeZone() async throws {
        let now = Fixtures.date(2026, 6, 15, 23, 50, in: zone)
        let report = try await reporter().report(.next, at: now)
        let next = try #require(report.next)

        #expect(report.version == 1)
        #expect(report.location == .init(name: "London", zone: nil, timeZone: "Europe/London"))
        #expect(report.method == "muslimWorldLeague")
        #expect(next.id == "fajr")
        #expect(next.name == "FAJR")
        #expect(next.time.hasPrefix("2026-06-16T"))
        #expect(next.time.hasSuffix("+01:00"))
        #expect(next.minutesRemaining > 0)
        #expect(report.today == nil)
        #expect(report.days == nil)
    }

    @Test func todayListsEveryTimeInTheChosenFormat() async throws {
        let report = try await reporter().report(.today, at: Fixtures.date(2026, 6, 15, 15, in: zone))
        let today = try #require(report.today)

        #expect(today.date == "2026-06-15")
        #expect(today.times.map(\.id) == ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"])
        #expect(today.times[2].displayTime == "13:01" || today.times[2].displayTime == "13:02")
        #expect(report.current == "dhuhr")
        #expect(report.next?.id == "asr")
        #expect(report.text().contains("ASR      17:"))
    }

    @Test func currentIsIshaAfterMidnight() async throws {
        let night = Fixtures.date(2027, 1, 1, 1, 30, in: zone)
        #expect(try await reporter().report(.today, at: night).current == "isha")
    }

    @Test func monthListsEveryDay() async throws {
        let report = try await reporter().report(.month, at: Fixtures.date(2027, 2, 10, 12, in: zone))
        #expect(report.days?.count == 28)
        #expect(report.days?.first?.date == "2027-02-01")
        #expect(report.next == nil)
        #expect(report.text().split(separator: "\n").count == 30)
    }

    @Test func jsonRoundTripsWithoutCoordinates() async throws {
        let report = try await reporter().report(.today, at: Fixtures.londonNoon)
        let json = try report.json()
        #expect(try JSONDecoder().decode(PrayerReport.self, from: Data(json.utf8)) == report)
        #expect(!json.contains("51.5"))
        #expect(!json.contains("latitude"))
    }

    @Test func sharedSettingsRoundTripAndNeverFallBack() throws {
        let suite = "SolatCoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SharedSettingsStore(defaults: defaults)
        #expect(try store.load() == nil)

        let settings = SharedSettings(preferences: Fixtures.londonPreferences, timeFormat: .twelveHour)
        try store.save(settings)
        #expect(try store.load() == settings)

        defaults.set(Data("{}".utf8), forKey: "sharedSettings")
        #expect(throws: DecodingError.self) { try store.load() }
    }

    private func reporter() -> PrayerReporter {
        PrayerReporter(
            service: PrayerScheduleService(provider: RecordingProvider()),
            settings: SharedSettings(preferences: Fixtures.londonPreferences, timeFormat: .twentyFourHour),
            locale: Locale(identifier: "en_US"),
            slotName: { $0.rawValue.uppercased() },
            placeName: { _ in "London" }
        )
    }
}
