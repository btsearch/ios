import Foundation
import Testing
@testable import towerbird

@MainActor
struct StationCounterpartTests {
    private typealias Fixtures = StationTestFixtures

    private func site(stationID: Int?) throws -> OfficialSite {
        var site: [String: Any] = ["id": 42, "siteId": "BT12345", "operatorId": Fixtures.orange, "status": "inService"]
        if let stationID { site["stationId"] = stationID }
        return try Fixtures.decode(site)
    }

    @Test func aStationSwitchesBackToTheSiteItCameFromBeforeItsLinksAreIn() {
        let model = StationDetailModel(stationID: 1862, cached: nil)

        #expect(model.counterpart(switchedFrom: .register(43)) == .register(43))
        #expect(model.counterpart(switchedFrom: nil) == nil)
        #expect(model.counterpart(switchedFrom: .database(7)) == nil)
    }

    @Test func aRegisterSiteSwitchesToItsLinkedStation() throws {
        let linked = RegisterSiteModel(siteID: 42, cached: try site(stationID: 1862))
        #expect(linked.counterpart(switchedFrom: nil) == .database(1862))
        #expect(linked.counterpart(switchedFrom: .database(7)) == .database(1862), "the register's link wins")

        let unlinked = RegisterSiteModel(siteID: 42, cached: try site(stationID: nil))
        #expect(unlinked.counterpart(switchedFrom: .database(1862)) == .database(1862))
        #expect(unlinked.counterpart(switchedFrom: nil) == nil)
    }

    @Test func aCachedSiteShowsAtOnceButOffersNoNewStationUntilItsRecordIsIn() throws {
        let model = RegisterSiteModel(siteID: 42, cached: try site(stationID: nil))

        #expect(model.site.value?.code == "BT12345")
        #expect(!model.isSiteFresh)
    }

    @Test func aStationFromTheMapShowsAtOnceWithItsNeighbours() throws {
        var location = Fixtures.location
        location["stations"] = [
            Fixtures.station(),
            Fixtures.station(id: 52782, operatorID: Fixtures.tMobile, hostStationID: 1862),
        ]
        let cached: Location = try Fixtures.decode(location)

        let model = StationDetailModel(stationID: 1862, cached: nil, locationID: 501, cachedLocation: cached)

        #expect(model.station.value?.id == 1862)
        #expect(model.station.value?.location?.id == 501)
        #expect(model.isSeeded, "the full record still loads")
        #expect(model.neighbours.map(\.id) == [1862, 52782])
    }

    @Test func loadingDropsACachedLocationThatNoLongerListsTheStation() async throws {
        let server = try Server.parse("counterpart-tests.invalid").get()
        let tokens = TokenStore(server: server)
        let api = APIClient(tokens: tokens, server: server)
        let service = TowerbirdService(api: api)
        let catalog = try makeCatalog([:])
        let records = RecordCache(service: service, auth: AuthManager(tokens: tokens, api: api, server: server), catalog: catalog)
        var stale = Fixtures.location
        stale["stations"] = [Fixtures.station(id: 52782)]
        records.locations.store(try Fixtures.decode(stale), for: 501)
        let model = StationDetailModel(stationID: 1862, cached: try Fixtures.decode(Fixtures.station()), locationID: 501)

        let loading = Task { await model.load(service: service, catalog: catalog, records: records) }
        defer { loading.cancel() }
        let deadline = ContinuousClock.now + .seconds(5)
        while records.locations.cachedValue(for: 501) != nil, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(records.locations.cachedValue(for: 501) == nil, "the location is fetched again")
        #expect(model.neighbours.isEmpty)
    }

    @Test func aStationMissingFromTheMapsLocationWaitsForItsRecord() throws {
        var location = Fixtures.location
        location["stations"] = [Fixtures.station(id: 52782)]
        let cached: Location = try Fixtures.decode(location)

        let model = StationDetailModel(stationID: 1862, cached: nil, locationID: 501, cachedLocation: cached)

        #expect(model.station.value == nil)
        #expect(!model.isSeeded)
        #expect(model.neighbours.isEmpty, "a location that doesn't list the station leaves the neighbours to its own record")
    }
}
