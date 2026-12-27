import CoreLocation
import Foundation

public enum LocationError: Error, Equatable, Sendable {
    /// The user declined, or a policy restricts, location access for Solat.
    case denied
    /// Location Services couldn't determine a position.
    case unavailable
    /// A request is already in progress.
    case busy
}

/// Requests a one-time location fix. Coordinates are only used on device.
@MainActor
public final class CurrentLocationProvider: NSObject {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D, any Error>?

    override public init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    public var isRequesting: Bool {
        continuation != nil
    }

    /// Returns the current position, named after the town or city it is in.
    ///
    /// The name and time zone come from Apple's reverse geocoder. If that lookup fails, `fallbackName` and the
    /// Mac's time zone are used instead.
    public func currentLocation(fallbackName: String) async throws -> PrayerLocation {
        guard continuation == nil else { throw LocationError.busy }
        let coordinate = try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            handleAuthorization(manager.authorizationStatus)
        }
        let placemark = try? await CLGeocoder()
            .reverseGeocodeLocation(CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
            .first
        return PrayerLocation(
            name: placemark.flatMap(Self.placeName) ?? fallbackName,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            timeZoneIdentifier: (placemark?.timeZone ?? .current).identifier
        )
    }

    /// The most specific well-known name for a place, such as "Shah Alam" or "Petaling Jaya".
    private static func placeName(_ placemark: CLPlacemark) -> String? {
        [placemark.locality, placemark.subAdministrativeArea, placemark.administrativeArea, placemark.country]
            .lazy
            .compactMap(\.self)
            .first { !$0.isEmpty }
    }

    private func handleAuthorization(_ status: CLAuthorizationStatus) {
        guard continuation != nil else { return }
        switch status {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(.failure(LocationError.denied))
        default: manager.requestLocation()
        }
    }

    private func finish(_ result: Result<CLLocationCoordinate2D, any Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }
}

/// CoreLocation calls the delegate on the thread that created the manager, which is the main thread here.
extension CurrentLocationProvider: @preconcurrency CLLocationManagerDelegate {
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        handleAuthorization(manager.authorizationStatus)
    }

    public func locationManager(_: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        finish(.success(coordinate))
    }

    public func locationManager(_: CLLocationManager, didFailWithError error: any Error) {
        if (error as? CLError)?.code == .denied {
            finish(.failure(LocationError.denied))
        } else {
            finish(.failure(LocationError.unavailable))
        }
    }
}
