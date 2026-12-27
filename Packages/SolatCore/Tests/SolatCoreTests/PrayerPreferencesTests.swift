import Foundation
@testable import SolatCore
import Testing

struct PrayerPreferencesTests {
    @Test func publishedMethodsUseMalaysianTime() {
        var preferences = Fixtures.londonPreferences
        #expect(preferences.scheduleTimeZone.identifier == "Europe/London")

        preferences.method = .jakim
        #expect(preferences.scheduleTimeZone.identifier == "Asia/Kuala_Lumpur")
        #expect(preferences.prayerMethod == .eSolat)
    }

    @Test func hanafiAsrCustomizesThePreset() throws {
        var preferences = Fixtures.londonPreferences
        preferences.asrMethod = .hanafi

        let settings = try #require(preferences.prayerMethod.calculationSettings)
        #expect(settings.asrSchool == .hanafi)
        #expect(settings.fajrAngle == PrayerMethod.muslimWorldLeague.calculationSettings?.fajrAngle)
    }

    @Test func hanafiAsrDoesNotAffectPublishedTimetables() {
        let preferences = PrayerPreferences(location: .kualaLumpur, method: .waktuSolat, asrMethod: .hanafi)
        #expect(preferences.prayerMethod == .waktuSolat)
    }

    @Test func decodingFillsMissingAndUnknownFieldsWithDefaults() throws {
        let json = Data(#"{"method":"someFutureMethod"}"#.utf8)
        let preferences = try JSONDecoder().decode(PrayerPreferences.self, from: json)
        #expect(preferences == .default)
    }

    @Test func userDefaultsStoreRoundTrips() throws {
        let suite = "SolatCoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = UserDefaultsPreferencesStore(defaults: defaults)
        #expect(store.load() == .default)

        store.save(Fixtures.londonPreferences)
        #expect(store.load() == Fixtures.londonPreferences)
    }

    @Test func locationValidation() {
        var location = Fixtures.london
        #expect(location.isValid)
        location.latitude = 91
        #expect(!location.isValid)
        location = Fixtures.london
        location.timeZoneIdentifier = "Mars/Olympus_Mons"
        #expect(!location.isValid)
    }
}
