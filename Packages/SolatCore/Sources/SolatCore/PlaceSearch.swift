import Foundation
import Observation

/// A place offered while the user types, such as "Shah Alam" in "Selangor, Malaysia".
public struct PlaceSuggestion: Identifiable, Hashable, Sendable {
    public let title: String
    public let subtitle: String

    public init(title: String, subtitle: String) {
        self.title = title
        self.subtitle = subtitle
    }

    public var id: String {
        "\(title)\n\(subtitle)"
    }
}

public enum PlaceSearchError: Error, Equatable, Sendable {
    /// The place has no known coordinates or time zone.
    case notFound
}

/// Finds places by name. Abstracted so the search model can be tested without a network.
@MainActor
public protocol PlaceSearching: AnyObject {
    /// Places whose names match what has been typed so far. A newer call may cancel an older one.
    func suggestions(matching query: String) async throws -> [PlaceSuggestion]
    /// The coordinates and time zone of a place from the most recent suggestions.
    func location(for suggestion: PlaceSuggestion) async throws -> PrayerLocation
}

/// The state of a search field for places: what is typed, what it matches, and whether a lookup is under way.
@MainActor
@Observable
public final class PlaceSearchModel {
    public enum Status: Equatable, Sendable {
        case idle, searching, noResults, failed
    }

    public var query = "" {
        didSet {
            guard query != oldValue else { return }
            search()
        }
    }

    public private(set) var suggestions: [PlaceSuggestion] = []
    public private(set) var status = Status.idle
    /// Whether a chosen place's coordinates are being looked up.
    public private(set) var isResolving = false

    @ObservationIgnored private let searcher: any PlaceSearching
    @ObservationIgnored private let limit: Int
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private(set) var searchTask: Task<Void, Never>?

    /// - Parameter limit: The most suggestions to offer, so the list stays short enough to scan.
    public init(searcher: any PlaceSearching = MapKitPlaceSearcher(), limit: Int = 5) {
        self.searcher = searcher
        self.limit = limit
    }

    /// Looks up a suggestion's coordinates and time zone, and clears the search once it has them.
    public func location(for suggestion: PlaceSuggestion) async -> PrayerLocation? {
        guard !isResolving else { return nil }
        isResolving = true
        defer { isResolving = false }
        do {
            let location = try await searcher.location(for: suggestion)
            query = ""
            return location
        } catch {
            status = .failed
            return nil
        }
    }

    private func search() {
        searchTask?.cancel()
        generation += 1
        let generation = generation
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        // A single letter matches too much to be useful.
        guard text.count >= 2 else {
            searchTask = nil
            suggestions = []
            status = .idle
            return
        }
        status = .searching
        searchTask = Task {
            let result: Result<[PlaceSuggestion], any Error>
            do {
                result = try await .success(searcher.suggestions(matching: text))
            } catch {
                result = .failure(error)
            }
            // The query changed while this lookup ran; the newer one decides what shows.
            guard generation == self.generation else { return }
            switch result {
            case let .success(found):
                suggestions = Array(found.prefix(limit))
                status = found.isEmpty ? .noResults : .idle
            case .failure:
                suggestions = []
                status = .failed
            }
        }
    }
}
