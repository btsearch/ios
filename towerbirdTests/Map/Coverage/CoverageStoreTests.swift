import CoreLocation
import Foundation
import MapKit
import Synchronization
import Testing
@testable import towerbird

@MainActor
struct CoverageStoreTests {
    private final class Backend: Sendable {
        private let state = Mutex<(asked: [String], isBroken: Bool)>(([], false))

        var asked: [String] { state.withLock { $0.asked } }

        func setBroken(_ isBroken: Bool) { state.withLock { $0.isBroken = isBroken } }

        func answer(_ request: URLRequest, account: String = "") -> StubURLProtocol.Answer? {
            switch request.url?.lastPathComponent {
            case "settings": return (200, #"{"data":{"isMaintenanceMode":false,"features":{"observations":true}}}"#)
            case "501": return (200, CoverageStoreTests.location)
            case "sites": return (200, CoverageStoreTests.estimatedSites)
            case "cells":
                let isBroken = state.withLock { state in
                    state.asked.append(request.url?.queryValue("matchedStationIds") ?? "")
                    return state.isBroken
                }
                if isBroken { return (500, "{}") }
                return (200, MeasuredFixtures.page([
                    MeasuredFixtures.cell(account == "b" ? 30 : 10, stationID: 1, footprint: MeasuredFixtures.square(side: 0.01)),
                    MeasuredFixtures.cell(20, stationID: 2),
                ]))
            default: return nil
            }
        }
    }

    private nonisolated static var location: String {
        func station(_ id: Int, sightings: String) -> String {
            #"{"id":\#(id),"siteId":"\#(id)","status":"active","isConfirmed":true,"sightings":\#(sightings)}"#
        }
        let days = #"{"firstSeenOn":"2026-03-03","lastSeenOn":"2026-12-14"}"#
        let stations = [station(1, sightings: days), station(2, sightings: days), station(3, sightings: "null")].joined(separator: ",")
        return #"{"data":{"id":501,"latitude":50.24,"longitude":19.02,"stations":[\#(stations)]}}"#
    }

    private nonisolated static var estimatedSites: String {
        let sites = [(71, 1, 10), (72, 2, 20)].map { id, operatorID, cellID in
            """
            {"id":\(id),"node":"enb","enbid":\(id),"operatorId":\(operatorID),"latitude":50.24,"longitude":19.02,"status":"unmatched","isPublic":true,
             "cells":[{"id":\(cellID),"rat":"lte","bandId":1,"clid":1}]}
            """
        }
        return #"{"data":[\#(sites.joined(separator: ","))]}"#
    }

    private static let one = CoveragePlace.station(id: 1, locationID: 501)
    private static let two = CoveragePlace.station(id: 2, locationID: 501)

    private static func map(_ host: String, backend: Backend, keepsChoice: Bool = false) async throws -> ObservedMap {
        let server = try Server.parse(host).get()
        if !keepsChoice { UserDefaults.standard.removeObject(forKey: server.storage.key(.coverage)) }
        let tokens = TokenStore(server: server, stored: nil)
        let api = APIClient(tokens: tokens, server: server, configuration: StubURLProtocol.configuration(for: server) { request, _ in backend.answer(request) })
        return try await map(server, service: TowerbirdService(api: api), auth: AuthManager(tokens: tokens, api: api, server: server))
    }

    private static func map(_ server: Server, service: TowerbirdService, auth: AuthManager) async throws -> ObservedMap {
        let catalog = Catalog.signedOut(on: server, service: service)
        await catalog.reloadSettings()
        let records = RecordCache(service: service, auth: auth, catalog: catalog)
        return ObservedMap(service: service, catalog: catalog, records: records, server: server, auth: auth, shared: SharedFilterState(), preferences: ObservedPreferences())
    }

    @Test
    func theMeasuredStationsOfAPlaceLoadTogetherAndBecomeTabs() async throws {
        let backend = Backend()
        let coverage = try await Self.map("coverage-tabs-tests.invalid", backend: backend).coverage
        coverage.open(Self.one)
        try await waitUntil { coverage.shown?.ready != nil }
        coverage.pickStation(Self.two)

        #expect(coverage.shown?.tabs.map(\.id) == [1, 2])
        #expect(coverage.shown?.ready?.band.cells.map(\.id) == [20])
        #expect(backend.asked == ["1,2"])
    }

    @Test
    func theCameraFitsOnceAndNeverAfterTheReaderMovedTheMap() async throws {
        let backend = Backend()
        let coverage = try await Self.map("coverage-fit-tests.invalid", backend: backend).coverage
        var fits = 0
        coverage.onFit = { _ in fits += 1 }

        backend.setBroken(true)
        coverage.open(Self.one)
        try await waitUntil { coverage.isFailed }
        backend.setBroken(false)
        coverage.retry()
        try await waitUntil { coverage.shown?.ready != nil }
        coverage.pickCell(10)
        #expect(fits == 1)
        #expect(coverage.frame != nil)

        coverage.hide()
        coverage.open(Self.two, afterFlight: true)
        coverage.dropFrame()
        try await waitUntil { coverage.shown?.ready != nil }
        coverage.flightDidEnd()
        #expect(fits == 1)
        #expect(coverage.frame == nil)
    }

    @Test
    func anotherPickDropsTheWaitingFitAndACellPickedFromAfarGetsOne() async throws {
        let coverage = try await Self.map("coverage-pick-tests.invalid", backend: Backend()).coverage
        var fits = 0
        coverage.onFit = { _ in fits += 1 }
        coverage.open(Self.one, afterFlight: true)
        try await waitUntil { coverage.shown?.ready != nil }
        coverage.pickStation(Self.two)
        coverage.flightDidEnd()
        #expect(fits == 0)

        coverage.pickStation(Self.one)
        coverage.regionDidChange(zoom: CoverageLayer.minZoom - 1)
        coverage.pickCell(nil)
        #expect(fits == 0)
        coverage.pickCell(10)
        #expect(fits == 1)
    }

    @Test
    func theSheetFramesWhatShowsNowAndNothingOnceAnotherPlaceIsPicked() async throws {
        let coverage = try await Self.map("coverage-frame-tests.invalid", backend: Backend()).coverage
        coverage.open(Self.one)
        try await waitUntil { coverage.frame != nil }
        #expect(coverage.frame?.outlines.isEmpty == false)

        coverage.pickStation(Self.two)
        #expect(coverage.frame?.outlines.isEmpty == true)

        coverage.dropFrame()
        #expect(coverage.frame == nil)
    }

    @Test
    func oneCellAsksForItsOwnTilesAndHidesTheOtherStations() async throws {
        let coverage = try await Self.map("coverage-cell-tests.invalid", backend: Backend()).coverage
        coverage.open(Self.one)
        try await waitUntil { coverage.layer != nil }
        #expect(coverage.loneMarker == nil)

        coverage.pickCell(10)
        #expect(coverage.layer?.squares?.tileJSON.query() == "observedCellIds=10")
        #expect(coverage.loneMarker?.selection == .location(501))

        coverage.showAllCells()
        #expect(coverage.loneMarker == nil)
    }

    @Test
    func oneCellOfAnEstimatedPlaceShowsTheRingOfTheWholePoint() async throws {
        let map = try await Self.map("coverage-estimated-tests.invalid", backend: Backend())
        let center = CLLocationCoordinate2D(latitude: 50.24, longitude: 19.02)
        map.regionDidChange(MKCoordinateRegion(center: center, latitudinalMeters: 2000, longitudinalMeters: 2000), zoom: 14)
        try await waitUntil { map.estimatedSites.site(72) != nil }
        map.coverage.open(.estimatedSite(id: 71, isMine: false))
        try await waitUntil { map.coverage.shown?.ready != nil }

        map.coverage.pickStation(.estimatedSite(id: 72, isMine: false))
        map.coverage.pickCell(20)
        #expect(map.coverage.shown?.station?.id == 72)
        #expect(map.coverage.loneMarker?.selection == .estimatedSite(71))
    }

    @Test
    func anOwnSiteThatJoinsLaterMakesTheChoiceOwn() async throws {
        let host = "coverage-own-tests.invalid"
        let server = try Server.parse(host).get()
        UserDefaults.standard.removeObject(forKey: server.storage.key(.coverage))
        let accounts = try SwitchingAccounts(host) { [backend = Backend()] in backend.answer($0, account: $1) }
        let catalog = Catalog.signedOut(on: server, service: accounts.service)
        await catalog.reloadSettings()
        let layers = ObservedLayers(catalog: catalog, server: server, auth: accounts.auth, preferences: ObservedPreferences(), savePreferences: { _ in })
        var mayAnswer = false
        let sites = EstimatedSitesStore(catalog: catalog) { _ in Self.page(of: 1, isMine: false) } mine: { _ in
            while !mayAnswer { try await Task.sleep(for: .milliseconds(5)) }
            return Self.page(of: 2, isMine: true)
        }
        let coverage = CoverageStore(
            layers: layers, estimatedSites: sites, ownTiles: OwnTilesKeeper(auth: accounts.auth, api: server.apiURL), catalog: catalog,
            records: RecordCache(service: accounts.service, auth: accounts.auth, catalog: catalog), api: server.apiURL
        )
        sites.onCoveredChange = { coverage.stationsDidChange() }
        sites.cover(1)
        coverage.open(.estimatedSite(id: 1, isMine: false))
        sites.update(BBox(west: 21, south: 52, east: 21.1, north: 52.1), includesMine: true, after: .zero)
        try await waitUntil { !sites.covered.isEmpty }
        #expect(layers.coverage?.place.isMine == false)

        mayAnswer = true
        try await waitUntil { layers.coverage?.place == .estimatedSite(id: 1, isMine: true) }
    }

    private static func page(of siteID: Int, isMine: Bool) -> EstimatedSitesPage {
        let site = EstimatedSite.fixture(id: siteID, latitude: 52.05, longitude: 21.05, isPublic: !isMine, isMine: isMine)
        return EstimatedSitesPage(sites: [site], returned: 1, total: 1)
    }

    @Test
    func anotherAccountGetsItsOwnCells() async throws {
        let backend = Backend()
        let accounts = try SwitchingAccounts("coverage-switch-tests.invalid") { backend.answer($0, account: $1) }
        let server = try Server.parse("coverage-switch-tests.invalid").get()
        UserDefaults.standard.removeObject(forKey: server.storage.key(.coverage))
        await accounts.signIn(as: "a")
        let map = try await Self.map(server, service: accounts.service, auth: accounts.auth)
        accounts.auth.observeAccount { _ in map.coverage.accountDidChange() }
        map.coverage.open(Self.one)
        try await waitUntil { map.coverage.shown?.ready?.band.cells.map(\.id) == [10] }

        await accounts.signIn(as: "b")
        #expect(map.coverage.shown?.ready?.band.cells.map(\.id) != [10])
        try await waitUntil { map.coverage.shown?.ready?.band.cells.map(\.id) == [30] }
    }

    @Test
    func theChoiceComesBackAfterTheAppWasKilled() async throws {
        let backend = Backend()
        let host = "coverage-restore-tests.invalid"
        let before = try await Self.map(host, backend: backend)
        before.coverage.open(Self.one)
        try await waitUntil { before.coverage.shown?.ready != nil }
        before.coverage.pickCell(10)
        before.coverage.pickMetric(.sinr)

        let after = try await Self.map(host, backend: backend, keepsChoice: true)
        after.catalogDidLoad()
        try await waitUntil { after.coverage.shown?.ready != nil }
        #expect(after.coverage.shown?.ready?.cell?.id == 10)
        #expect(after.coverage.shown?.ready?.metric == .sinr)

        after.coverage.hide()
        #expect(try await Self.map(host, backend: backend, keepsChoice: true).layers.coverage == nil)
    }
}
