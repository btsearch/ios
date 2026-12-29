import Foundation
import Testing
@testable import towerbird

@MainActor
struct StationsModelTests {
    private let shared = SharedFilterState()

    private nonisolated static let oneStation = #"{"data":[{"id":7,"status":"active","isConfirmed":true}]}"#

    private func stationsModel(answer: @escaping @Sendable (_ text: String) -> StubURLProtocol.Answer) throws -> StationsModel {
        let server = try Server.parse("stations-\(UUID().uuidString.lowercased()).invalid").get()
        let configuration = StubURLProtocol.configuration(for: server) { request, _ in
            answer(request.url?.queryValue("q") ?? "")
        }
        let api = APIClient(tokens: TokenStore(server: server, stored: nil), server: server, configuration: configuration)
        let service = TowerbirdService(api: api)
        let catalog = try makeCatalog([:], on: server, service: service)
        return StationsModel(server: server, service: service, catalog: catalog, location: LocationProvider(), filters: shared)
    }

    @Test func anEmptyResultDoesNotShowTheFailureOfAnotherSearch() async throws {
        let model = try stationsModel { $0 == "empty" ? (200, #"{"data":[]}"#) : (500, "{}") }
        shared.main.query = "empty"
        let empty = try #require(model.query(for: model.browsing))
        await model.load(empty, into: model.browsing)
        shared.main.query = "broken"
        let broken = try #require(model.query(for: model.browsing))
        await model.load(broken, into: model.browsing)
        #expect(model.browsing.errorMessage(for: broken) != nil)

        await model.load(empty, into: model.browsing)

        #expect(model.browsing.loadedQuery == empty)
        #expect(model.browsing.errorMessage(for: empty) == nil)
    }

    @Test func theSearchTabTakesOverTheMapsListOnlyForTheSameSearch() async throws {
        let model = try stationsModel { _ in (200, Self.oneStation) }
        shared.main.query = "orange"
        await model.load(try #require(model.query(for: model.browsing)), into: model.browsing)

        model.searchText = "play"
        model.reuseBrowsingResults()
        #expect(model.searching.loadedQuery == nil)

        model.searchText = "orange"
        model.reuseBrowsingResults()
        #expect(model.searching.loadedQuery == model.browsing.loadedQuery)
        #expect(model.searching.stations.map(\.id) == [7])
    }

    @Test func aLoadEndingAfterTheListWasTakenOverChangesNothing() async throws {
        let released = DispatchSemaphore(value: 0)
        let model = try stationsModel { text in
            if text == "play" { released.wait() }
            return (200, text == "play" ? #"{"data":[]}"# : Self.oneStation)
        }
        shared.main.query = "orange"
        await model.load(try #require(model.query(for: model.browsing)), into: model.browsing)
        model.searchText = "play"
        let slow = try #require(model.query(for: model.searching))

        let loading = Task { await model.load(slow, into: model.searching) }
        try await waitUntil { model.searching.isLoading }
        model.searching.adopt(model.browsing)
        released.signal()

        #expect(await loading.value == nil)
        #expect(model.searching.loadedQuery == model.browsing.loadedQuery)
        #expect(model.searching.stations.map(\.id) == [7])
        #expect(!model.searching.isLoading)
    }
}
