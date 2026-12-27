import CoreLocation
import Foundation
import MapKit

/// Searches for towns, cities and regions with Apple's MapKit. Only the typed text is sent; the saved location
/// isn't.
@MainActor
public final class MapKitPlaceSearcher: NSObject, PlaceSearching {
    private var completer: MKLocalSearchCompleter?
    private var continuation: CheckedContinuation<[PlaceSuggestion], any Error>?
    private var completions: [PlaceSuggestion.ID: MKLocalSearchCompletion] = [:]

    public func suggestions(matching query: String) async throws -> [PlaceSuggestion] {
        finish(.failure(CancellationError()))
        // A new completer for each query always reports back, even when the text repeats an earlier one.
        let completer = MKLocalSearchCompleter()
        completer.delegate = self
        completer.resultTypes = .address
        completer.addressFilter = MKAddressFilter(
            including: [.locality, .subLocality, .subAdministrativeArea, .administrativeArea]
        )
        self.completer = completer
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            completer.queryFragment = query
        }
    }

    public func location(for suggestion: PlaceSuggestion) async throws -> PrayerLocation {
        guard let completion = completions[suggestion.id] else { throw PlaceSearchError.notFound }
        let request = MKLocalSearch.Request(completion: completion)
        request.resultTypes = .address
        let response = try await MKLocalSearch(request: request).start()
        guard let item = response.mapItems.first else { throw PlaceSearchError.notFound }

        let coordinate = item.placemark.coordinate
        var timeZone = item.timeZone
        if timeZone == nil {
            timeZone = try? await CLGeocoder()
                .reverseGeocodeLocation(CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
                .first?.timeZone
        }
        // Calculated times depend on the zone, so a guess would show the wrong times.
        guard let timeZone else { throw PlaceSearchError.notFound }
        return PrayerLocation(
            name: suggestion.title,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            timeZoneIdentifier: timeZone.identifier
        )
    }

    private func finish(_ result: Result<[PlaceSuggestion], any Error>) {
        continuation?.resume(with: result)
        continuation = nil
        completer?.delegate = nil
        completer = nil
    }
}

/// MapKit calls the delegate on the main thread.
extension MapKitPlaceSearcher: @preconcurrency MKLocalSearchCompleterDelegate {
    public func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        guard completer === self.completer else { return }
        // The completions stay here for `location(for:)`; only their names cross to the caller.
        var suggestions: [PlaceSuggestion] = []
        completions = [:]
        for completion in completer.results {
            let suggestion = PlaceSuggestion(title: completion.title, subtitle: completion.subtitle)
            guard completions[suggestion.id] == nil else { continue }
            completions[suggestion.id] = completion
            suggestions.append(suggestion)
        }
        finish(.success(suggestions))
    }

    public func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
        guard completer === self.completer else { return }
        finish(.failure(error))
    }
}
