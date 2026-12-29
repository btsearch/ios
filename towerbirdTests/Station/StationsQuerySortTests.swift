import CoreLocation
import Foundation
import Testing
@testable import towerbird

struct StationsQuerySortTests {
    private func query(_ text: String = "", bandIDs: [String] = [], order: StationsQuery.Order = .sorted(.relevance), operators: Set<Int> = []) -> StationsQuery {
        var filters = MapFilters()
        filters.query = text
        filters.operatorIDs = operators
        return StationsQuery(filters: filters, bandIDs: bandIDs, order: order)
    }

    @Test func withoutLocationTheListFallsBackToRecentlyUpdated() {
        #expect(StationSort.nearest.applicable(hasText: false, hasLocation: false) == .recentlyUpdated)
        #expect(!StationSort.Field.offered(hasText: false, hasLocation: false).contains(.nearest))
    }

    @Test func withLocationNearestFirstIsOffered() {
        #expect(StationSort.nearest.applicable(hasText: false, hasLocation: true) == .nearest)
        #expect(StationSort.Field.offered(hasText: false, hasLocation: true).first == .nearest)
    }

    @Test func aSearchSortsByRelevanceAndNeverByDistance() {
        #expect(StationSort.Field.offered(hasText: true, hasLocation: true).first == .relevance)
        #expect(StationSort.nearest.applicable(hasText: true, hasLocation: true) == .recentlyUpdated)
        #expect(StationSort.relevance.applicable(hasText: false, hasLocation: true) == .recentlyUpdated)
    }

    @Test func aSavedSortReadsBack() {
        #expect(StationSort(rawValue: StationSort.recentlyUpdated.rawValue) == .recentlyUpdated)
        #expect(StationSort.recentlyUpdated.rawValue == "-updatedAt")
        #expect(StationSort(rawValue: "-distance") == nil)
    }

    @Test func aNewSortReloadsAtOnceWhileTypingWaitsForThePause() {
        let loaded = query("orange")

        #expect(query("orange", order: .sorted(.recentlyUpdated)).pause(after: loaded, typed: true) == nil)
        #expect(query("orange roof").pause(after: loaded, typed: true) == InputPause.typing)
        #expect(query("orange roof").pause(after: loaded, typed: false) == nil, "the map's query was already typed out there")
        #expect(query("orange", operators: [6]).pause(after: loaded, typed: true) == StationsQuery.filterPause)
        #expect(query("orange").pause(after: nil, typed: true) == nil)
    }

    @Test func theListStaysAnchoredUntilTheUserMovesAway() {
        let loadedAt = CLLocation(latitude: 50.24, longitude: 19.02)
        let nearby = CLLocation(latitude: 50.2410, longitude: 19.02)
        let away = CLLocation(latitude: 50.2500, longitude: 19.02)

        #expect(StationsQuery.anchor(loadedAt: loadedAt, here: nearby).latitude == loadedAt.coordinate.latitude)
        #expect(StationsQuery.anchor(loadedAt: loadedAt, here: away).latitude == away.coordinate.latitude)
        #expect(StationsQuery.anchor(loadedAt: nil, here: nearby).latitude == nearby.coordinate.latitude)
    }
}

@MainActor
struct StationsListSortTests {
    @Test func theMapQueryAndTheTypedSearchKeepTheirOwnSorts() throws {
        let server = try Server.parse("stations-sort-\(UUID().uuidString.lowercased()).invalid").get()
        let service = TowerbirdService(api: APIClient(tokens: TokenStore(server: server), server: server))
        let shared = SharedFilterState()
        let model = StationsModel(server: server, service: service, catalog: .signedOut(on: server), location: LocationProvider(), filters: shared)
        try? FileManager.default.removeItem(at: server.storage.folder(.catalog))

        model.searchText = "orange"
        model.pick(.added, from: model.searching.textSort, in: model.searching)
        shared.main.query = "katowice"

        #expect(model.searching.textSort == StationSort(field: .added, isDescending: true), "a map search doesn't reset the Search tab")
        #expect(model.browsing.textSort == .relevance)

        model.pick(.siteID, from: model.browsing.textSort, in: model.browsing)
        model.searchText = ""
        model.searchText = "play"

        #expect(model.browsing.textSort.field == .siteID, "starting a new typed search doesn't reset the map's list")
        #expect(model.searching.textSort == .relevance)
    }
}
