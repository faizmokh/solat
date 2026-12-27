import Foundation
@testable import SolatCore
import Testing

@MainActor
struct PlaceSearchModelTests {
    @Test func offersSuggestionsForTheTrimmedQuery() async {
        let searcher = StubSearcher(results: ["Shah Alam": [.shahAlam]])
        let model = PlaceSearchModel(searcher: searcher)

        model.query = " Shah Alam "
        #expect(model.status == .searching)
        await model.searchTask?.value

        #expect(searcher.queries == ["Shah Alam"])
        #expect(model.suggestions == [.shahAlam])
        #expect(model.status == .idle)
    }

    @Test func ignoresQueriesShorterThanTwoCharacters() async {
        let searcher = StubSearcher(results: ["Sh": [.shahAlam]])
        let model = PlaceSearchModel(searcher: searcher)
        model.query = "Sh"
        await model.searchTask?.value

        model.query = "S"

        #expect(model.searchTask == nil)
        #expect(model.suggestions.isEmpty)
        #expect(model.status == .idle)
        #expect(searcher.queries == ["Sh"])
    }

    @Test func keepsOnlyTheFirstFewSuggestions() async {
        let many = (1 ... 8).map { PlaceSuggestion(title: "Place \($0)", subtitle: "") }
        let model = PlaceSearchModel(searcher: StubSearcher(results: ["Place": many]), limit: 3)

        model.query = "Place"
        await model.searchTask?.value

        #expect(model.suggestions == Array(many.prefix(3)))
    }

    @Test func reportsWhenNothingMatches() async {
        let model = PlaceSearchModel(searcher: StubSearcher())

        model.query = "Nowhere"
        await model.searchTask?.value

        #expect(model.suggestions.isEmpty)
        #expect(model.status == .noResults)
    }

    @Test func reportsAFailedSearch() async {
        let model = PlaceSearchModel(searcher: StubSearcher(failure: URLError(.notConnectedToInternet)))

        model.query = "London"
        await model.searchTask?.value

        #expect(model.suggestions.isEmpty)
        #expect(model.status == .failed)
    }

    @Test func aNewerQueryReplacesASlowerOlderOne() async {
        let searcher = StubSearcher(results: ["Lo": [.shahAlam], "Lon": [.london]], slowQueries: ["Lo"])
        let model = PlaceSearchModel(searcher: searcher)

        model.query = "Lo"
        let older = model.searchTask
        model.query = "Lon"
        await older?.value
        await model.searchTask?.value

        #expect(model.suggestions == [.london])
        #expect(model.status == .idle)
    }

    @Test func choosingASuggestionReturnsItsLocationAndClearsTheSearch() async {
        let searcher = StubSearcher(results: ["London": [.london]], locations: [.london: Fixtures.london])
        let model = PlaceSearchModel(searcher: searcher)
        model.query = "London"
        await model.searchTask?.value

        let location = await model.location(for: .london)

        #expect(location == Fixtures.london)
        #expect(model.query.isEmpty)
        #expect(model.suggestions.isEmpty)
        #expect(!model.isResolving)
    }

    @Test func aPlaceThatCannotBeResolvedKeepsTheSuggestions() async {
        let model = PlaceSearchModel(searcher: StubSearcher(results: ["London": [.london]]))
        model.query = "London"
        await model.searchTask?.value

        let location = await model.location(for: .london)

        #expect(location == nil)
        #expect(model.query == "London")
        #expect(model.suggestions == [.london])
        #expect(model.status == .failed)
    }
}

private extension PlaceSuggestion {
    static let shahAlam = PlaceSuggestion(title: "Shah Alam", subtitle: "Selangor, Malaysia")
    static let london = PlaceSuggestion(title: "London", subtitle: "England")
}

@MainActor
private final class StubSearcher: PlaceSearching {
    private(set) var queries: [String] = []
    private let results: [String: [PlaceSuggestion]]
    private let locations: [PlaceSuggestion: PrayerLocation]
    private let slowQueries: Set<String>
    private let failure: (any Error)?

    init(
        results: [String: [PlaceSuggestion]] = [:],
        locations: [PlaceSuggestion: PrayerLocation] = [:],
        slowQueries: Set<String> = [],
        failure: (any Error)? = nil
    ) {
        self.results = results
        self.locations = locations
        self.slowQueries = slowQueries
        self.failure = failure
    }

    func suggestions(matching query: String) async throws -> [PlaceSuggestion] {
        queries.append(query)
        if slowQueries.contains(query) {
            // Ignores cancellation, as a lookup already on its way would.
            await Task.detached { try? await Task.sleep(for: .milliseconds(50)) }.value
        }
        if let failure {
            throw failure
        }
        return results[query] ?? []
    }

    func location(for suggestion: PlaceSuggestion) async throws -> PrayerLocation {
        guard let location = locations[suggestion] else { throw PlaceSearchError.notFound }
        return location
    }
}
