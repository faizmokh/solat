import Foundation
@testable import SolatCore
import Testing

@MainActor
struct PrayerTimesModelTests {
    private func makeModel(
        provider: RecordingProvider = RecordingProvider(),
        store: InMemoryPreferencesStore = InMemoryPreferencesStore(Fixtures.londonPreferences)
    ) -> PrayerTimesModel {
        PrayerTimesModel(service: PrayerScheduleService(provider: provider), store: store, now: { Fixtures.londonNoon })
    }

    @Test func loadsPreferencesFromTheStore() {
        let model = makeModel()
        #expect(model.preferences == Fixtures.londonPreferences)
        #expect(model.snapshot == nil)
    }

    @Test func reloadPublishesASnapshot() async {
        let model = makeModel()
        await model.reload()

        #expect(model.snapshot?.next.time ?? .distantPast > Fixtures.londonNoon)
        #expect(model.lastError == nil)
        #expect(!model.isLoading)
    }

    @Test func reloadReportsFailures() async {
        let model = makeModel(provider: RecordingProvider(failure: PrayerTimesError.outsideZoneCoverage))
        await model.reload()

        #expect(model.snapshot == nil)
        #expect(model.lastError as? PrayerTimesError == .outsideZoneCoverage)
        #expect(!model.isLoading)
    }

    @Test func changingPreferencesSavesAndClearsTheStaleSnapshot() async {
        let store = InMemoryPreferencesStore(Fixtures.londonPreferences)
        let model = makeModel(store: store)
        await model.reload()
        #expect(model.snapshot != nil)

        model.preferences.asrMethod = .hanafi

        #expect(store.saved.asrMethod == .hanafi)
        #expect(model.snapshot == nil)
    }

    @Test func refreshIsPassedToTheProvider() async {
        let provider = RecordingProvider()
        let model = makeModel(provider: provider)
        await model.reload(refresh: true)

        #expect(await provider.requests.first?.refresh == true)
    }
}
