import Observation
import SolatCore

/// Moves the saved location to where the Mac is. The scenes share one, so progress and errors show wherever
/// the update was started.
@Observable
final class LocationUpdater {
    private(set) var isLocating = false
    private(set) var error: (any Error)?

    @ObservationIgnored private let locator = CurrentLocationProvider()

    /// Saves the current location in the model's preferences. Returns whether it was found.
    @discardableResult
    func useCurrentLocation(for model: PrayerTimesModel) async -> Bool {
        guard !isLocating else { return false }
        isLocating = true
        error = nil
        defer { isLocating = false }
        do {
            let fallback = String(localized: "Current Location")
            model.preferences.location = try await locator.currentLocation(fallbackName: fallback)
            return true
        } catch {
            self.error = error
            return false
        }
    }
}
