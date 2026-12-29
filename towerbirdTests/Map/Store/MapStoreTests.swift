import CoreLocation
import Foundation
import MapKit
import Synchronization
import Testing
import UIKit
@testable import towerbird

@MainActor
struct MapStoreTests {
    private final class Backend: Sendable {
        private let requests = Mutex(0)
        private let isEmpty = Mutex(false)
        private let isMeasuring = Mutex(true)
        private let places: [CLLocationCoordinate2D]
        private let total: Int

        init(places: [CLLocationCoordinate2D], total: Int? = nil) {
            self.places = places
            self.total = total ?? places.count
        }

        var asked: Int { requests.withLock { $0 } }

        var observes: Bool {
            get { isMeasuring.withLock { $0 } }
            set { isMeasuring.withLock { $0 = newValue } }
        }

        var findsNothing: Bool {
            get { isEmpty.withLock { $0 } }
            set { isEmpty.withLock { $0 = newValue } }
        }

        func answer(_ request: URLRequest) -> StubURLProtocol.Answer? {
            let rows = places.enumerated().map { #"{"id":\#($0.offset + 1),"latitude":\#($0.element.latitude),"longitude":\#($0.element.longitude)}"# }
            let path = request.url?.pathComponents ?? []
            if path.dropLast().last == "locations", let id = path.last.flatMap(Int.init), rows.indices.contains(id - 1) {
                return (200, #"{"data":\#(rows[id - 1])}"#)
            }
            if path.last == "settings" { return (200, #"{"data":{"isMaintenanceMode":false,"features":{"observations":\#(observes)}}}"#) }
            guard path.last == "locations" else { return nil }
            requests.withLock { $0 += 1 }
            if findsNothing { return (200, #"{"data":[],"paging":{"total":0}}"#) }
            return (200, #"{"data":[\#(rows.joined(separator: ","))],"paging":{"total":\#(total)}}"#)
        }
    }

    private static let inView = CLLocationCoordinate2D(latitude: 50.24, longitude: 19.02)
    private static let inMargin = CLLocationCoordinate2D(latitude: 50.24, longitude: 19.08)
    private static let sidePanel = UIEdgeInsets(top: 0, left: 404, bottom: 0, right: 60)

    private static func store(_ host: String, backend: Backend) throws -> MapStore {
        try map(host, backend: backend).store
    }

    private static func measuringStore(_ host: String, backend: Backend) async throws -> (store: MapStore, catalog: Catalog) {
        let (store, catalog) = try map(host, backend: backend)
        await catalog.reloadSettings()
        return (store, catalog)
    }

    private static func map(_ host: String, backend: Backend) throws -> (store: MapStore, catalog: Catalog) {
        try map(host) { request, _ in backend.answer(request) }
    }

    private static func map(_ host: String, lookups: [String: String] = [:], answer: @escaping StubURLProtocol.RequestHandler) throws -> (store: MapStore, catalog: Catalog) {
        let server = try Server.parse(host).get()
        let tokens = TokenStore(server: server, stored: nil)
        let api = APIClient(tokens: tokens, server: server, configuration: StubURLProtocol.configuration(for: server, handler: answer))
        let service = TowerbirdService(api: api)
        let auth = AuthManager(tokens: tokens, api: api, server: server)
        let catalog = try makeCatalog(lookups, on: server, service: service)
        let records = RecordCache(service: service, auth: auth, catalog: catalog)
        let store = MapStore(
            service: service, catalog: catalog, records: records, server: server, filters: SharedFilterState(),
            lists: ListsStore(service: service, records: records, auth: auth), auth: auth
        )
        return (store, catalog)
    }

    private static func look(at longitude: Double, in store: MapStore) {
        let center = CLLocationCoordinate2D(latitude: 50.24, longitude: longitude)
        store.regionDidChange(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)), zoom: 12)
    }

    @Test func onlyLocationsInViewCountAndAPanCountsAgainWithoutARequest() async throws {
        let backend = Backend(places: [Self.inView, Self.inMargin])
        let store = try Self.store("map-count-tests.invalid", backend: backend)

        Self.look(at: 19.02, in: store)
        try await waitUntil { store.pins.count == 2 }
        #expect(store.summary.shown == 1)
        #expect(store.summary.total == 1)
        #expect(!store.summary.isTruncated)

        Self.look(at: 19.032, in: store)
        #expect(store.summary.shown == 2)
        try await Task.sleep(for: InputPause.mapMove + .milliseconds(200))
        #expect(backend.asked == 1)
        #expect(store.pins.count == 2)
    }

    // The saved setting is put back at once, because maps in other tests read it
    private static func hideStations(in store: MapStore) {
        let saved = MapDefaults.showsStations
        store.showsStations = false
        MapDefaults.showsStations = saved
    }

    @Test func withStationsOffOnlyTheOpenOneIsLoadedAndShownUntilItCloses() async throws {
        let backend = Backend(places: [Self.inView, Self.inMargin])
        let store = try Self.store("map-hidden-tests.invalid", backend: backend)
        Self.hideStations(in: store)

        Self.look(at: 19.02, in: store)
        store.select(.location(1))
        try await waitUntil { store.pins.map(\.id) == [.location(1)] }
        Self.look(at: 19.04, in: store)
        #expect(store.pins.map(\.id) == [.location(1)])
        #expect(!store.summary.countsLocations)

        store.select(nil)
        #expect(store.pins.isEmpty)
        try await Task.sleep(for: InputPause.mapMove + .milliseconds(200))
        #expect(backend.asked == 0)
    }

    @Test func turningStationsOffKeepsTheOpenOneAndASearchBringsTheOthersBack() async throws {
        let store = try Self.store("map-hidden-search-tests.invalid", backend: Backend(places: [Self.inView, Self.inMargin]))
        Self.look(at: 19.02, in: store)
        try await waitUntil { store.pins.count == 2 }
        store.select(.location(2))

        Self.hideStations(in: store)
        #expect(store.pins.map(\.id) == [.location(2)])

        store.filters.query = "Katowice"
        try await waitUntil { store.pins.count == 2 }
        #expect(store.summary.countsLocations)

        store.filters.query = ""
        #expect(store.pins.map(\.id) == [.location(2)])
    }

    @Test func withStationsOffAMeasuredStationKeepsItsPinWhileItsCoverageShows() async throws {
        let backend = Backend(places: [Self.inView, Self.inMargin])
        let (store, catalog) = try await Self.measuringStore("map-hidden-coverage-tests.invalid", backend: backend)
        Self.hideStations(in: store)
        store.observed.coverage.open(.station(id: 7, locationID: 1))
        defer { store.observed.coverage.hide() }
        try await waitUntil { store.pins.map(\.id) == [.location(1)] }

        store.select(.location(2))
        try await waitUntil { Set(store.pins.map(\.id)) == [.location(1), .location(2)] }
        store.observed.coverage.hide()
        #expect(store.pins.map(\.id) == [.location(2)])

        store.observed.coverage.open(.station(id: 7, locationID: 1))
        try await waitUntil { store.pins.count == 2 }
        backend.observes = false
        await catalog.reloadSettings()
        try await waitUntil { store.pins.map(\.id) == [.location(2)] }
    }

    @Test func aMeasuredStationMissingFromASearchGetsItsPinBackAfterIt() async throws {
        let backend = Backend(places: [Self.inView])
        let (store, _) = try await Self.measuringStore("map-hidden-measured-tests.invalid", backend: backend)
        Self.hideStations(in: store)
        store.observed.coverage.open(.station(id: 7, locationID: 1))
        defer { store.observed.coverage.hide() }
        try await waitUntil { store.pins.map(\.id) == [.location(1)] }

        backend.findsNothing = true
        Self.look(at: 19.02, in: store)
        store.filters.query = "Katowice"
        try await waitUntil { store.pins.isEmpty }

        store.filters.query = ""
        try await waitUntil { store.pins.map(\.id) == [.location(1)] }
    }

    @Test func aCutAnswerKeepsItsTotals() async throws {
        let store = try Self.store("map-cut-tests.invalid", backend: Backend(places: [Self.inView, Self.inMargin], total: 40))

        Self.look(at: 19.02, in: store)
        try await waitUntil { store.pins.count == 2 }

        #expect(store.summary.shown == 2)
        #expect(store.summary.total == 40)
        #expect(store.summary.isTruncated)
    }

    @Test(arguments: [179.98, -179.98])
    func aViewAcrossThe180thMeridianCountsBothSides(center: Double) async throws {
        let places = [179.99, -179.99, 179.9, -179.9].map { CLLocationCoordinate2D(latitude: 50.24, longitude: $0) }
        let store = try Self.store("map-meridian\(center > 0 ? "-east" : "-west")-tests.invalid", backend: Backend(places: places))

        Self.look(at: center, in: store)
        try await waitUntil { store.pins.count == 4 }

        #expect(store.summary.shown == 2)
    }

    @Test func whatIsOpenOnAStationSurvivesAnotherContainerButNotAnotherVisit() throws {
        let store = try Self.store("map-page-tests.invalid", backend: Backend(places: []))
        store.openStation(1862, at: 501, from: .pin)
        let page = try #require(store.presented?.page)
        page.database(1862, cached: nil).tab = .photos
        #expect(store.push(.user(username: "anna")))

        store.arrange(MapArrangement(sidePanel: Self.sidePanel))
        #expect(store.presented?.page === page)
        #expect(store.sheetPages.path == [.user(username: "anna")])
        #expect(store.isSheetExpanded)

        store.select(nil)
        #expect(store.presented?.page === page, "the closing sheet still shows it")
        store.openStation(1862, at: 501, from: .pin)
        #expect(store.presented?.page?.database(1862, cached: nil).tab == .details)
    }

    @Test func aToolReplacesTheStationAndGivesItBackAsItWas() throws {
        let store = try Self.store("map-tool-tests.invalid", backend: Backend(places: []))
        store.arrange(MapArrangement(sidePanel: Self.sidePanel))
        store.openStation(1862, at: 501, from: .pin)
        #expect(store.push(.user(username: "anna")))
        let page = try #require(store.presented?.page)

        store.panel = .filters
        #expect(store.presentedPanel == .filters)
        store.selectFromMap(nil)
        #expect(store.selection == .location(501), "a tap on the empty map leaves the hidden station alone")
        store.panel = .layers
        store.closePanel()

        #expect(store.presentedPanel == nil)
        #expect(store.presented?.page === page)
        #expect(store.sheetPages.path == [.user(username: "anna")])
        #expect(store.isSheetExpanded)
        store.closePanel()
        #expect(store.selection == nil)
    }

    @Test func theStationBehindAToolKeepsItsHeightUntilAnotherOneIsMeasured() throws {
        let store = try Self.store("map-fit-tests.invalid", backend: Backend(places: []))
        store.arrange(MapArrangement(sidePanel: Self.sidePanel))
        store.openStation(1862, at: 501, from: .pin)
        let station = MapPanelContent(try #require(store.presented))
        store.panelContent(station, didFit: MapPanelFit(height: 314))

        store.panel = .coverage
        store.panelContent(.tool(.coverage), didFit: MapPanelFit(height: 417, offersMore: true))
        store.closePanel()
        #expect(store.presented.map(MapPanelContent.init) == station)
        #expect(store.panelFits[station]?.height == 314)

        store.openStation(1863, at: 501, from: .pin)
        let other = MapPanelContent(try #require(store.presented))
        #expect(store.panelFits[other] == nil)
        store.panelContent(other, didFit: MapPanelFit(height: 290))
        #expect(store.panelFits[station] == nil)
        #expect(store.panelFits[.tool(.coverage)]?.height == 417)
    }

    @Test func aPanelClosesWithThePageItShows() throws {
        let store = try Self.store("map-closing-page-tests.invalid", backend: Backend(places: []))
        store.arrange(MapArrangement(sidePanel: Self.sidePanel))
        store.openStation(1862, at: 501, from: .pin)
        #expect(store.push(.user(username: "anna")))

        store.select(nil)
        #expect(store.sheetPages.path == [.user(username: "anna")])
        store.openStation(1863, at: 501, from: .pin)
        #expect(store.sheetPages.path.isEmpty)
        #expect(!store.isSheetExpanded)
    }

    private static let poland = [
        "countries": #"[{"code":"PL","capabilities":{"official":true,"emf":true}}]"#,
        "operators": #"[{"id":1,"countryCode":"PL","name":"Orange","links":[]}]"#,
        "bands": #"[{"id":1,"rat":"lte","name":"LTE 800","labelMhz":800}]"#,
    ]

    @Test func plannedEMFFollowsTheOperatorsOfAListAndOfTheMapAfterIt() async throws {
        let (store, _) = try Self.map("map-list-emf-tests.invalid", lookups: Self.poland) { request, _ in
            guard let url = request.url, url.lastPathComponent == "measurements" else { return (200, #"{"data":[]}"#) }
            let latitudes = url.queryValue("operatorIds") == "1" ? [50.24] : [50.24, 50.25]
            let rows = latitudes.map { #"{"location":{"latitude":\#($0),"longitude":19.02}}"# }
            return (200, #"{"data":[\#(rows.joined(separator: ","))]}"#)
        }
        let saved = MapDefaults.visibleLayers
        store.visibleLayers = [.plannedEMF]
        MapDefaults.visibleLayers = saved
        store.filters.operatorIDs = [1]
        Self.look(at: 19.02, in: store)
        try await waitUntil { store.plannedEMF.spots.count == 1 }

        store.show(.list(try decoded(UserList.self, #"{"id":"a","name":"a","isPublic":false}"#), coordinates: []), after: .zero)
        try await waitUntil { store.plannedEMF.spots.count == 2 }
        store.exitList()
        try await waitUntil { store.plannedEMF.spots.count == 1 }
    }

    @Test func registerBandLabelsThatFailedLoadAgainOnARetry() async throws {
        let isFailing = SwitchingAccounts.Switch()
        let hasFailed = SwitchingAccounts.Switch()
        isFailing.isOn = true
        let (store, _) = try Self.map("map-band-labels-tests.invalid", lookups: Self.poland) { request, _ in
            guard request.url?.lastPathComponent == "band-labels" else { return (200, #"{"data":[]}"#) }
            guard !isFailing.isOn else {
                hasFailed.isOn = true
                return (500, "{}")
            }
            return (200, #"{"data":[{"countryCode":"PL","labelMhz":900}]}"#)
        }
        Self.look(at: 19.02, in: store)
        try await waitUntil { hasFailed.isOn }

        isFailing.isOn = false
        try await waitUntil {
            store.retry()
            return store.filterContext.register?.bandLabels?.map(\.labelMhz) == [900]
        }
    }

    @Test func aTappedPinOpensItsStationOnlyWhenItHasJustOne() async throws {
        let (store, _) = try Self.map("map-tapped-pin-tests.invalid") { request, _ in
            guard request.url?.lastPathComponent == "locations" else { return nil }
            return (200, #"{"data":[{"id":1,"latitude":50.24,"longitude":19.02,"stations":[{"id":7}]},{"id":2,"latitude":50.25,"longitude":19.03,"stations":[{"id":8},{"id":9}]}]}"#)
        }
        Self.look(at: 19.02, in: store)
        try await waitUntil { store.pins.count == 2 }

        store.selectFromMap(.location(1))
        #expect(store.stationFocus?.stationID == 7)
        store.selectFromMap(.location(2))
        #expect(store.selection == .location(2))
        #expect(store.stationFocus == nil)
    }

    private static func windowShowing(_ store: MapStore) throws -> UIWindow {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 1210, height: 834)
        let container = MapContainerView(frame: window.bounds)
        container.controller = store.controller
        window.addSubview(container)
        window.isHidden = false
        window.layoutIfNeeded()
        store.arrange(MapArrangement(sidePanel: sidePanel))
        return window
    }

    @Test func aPinThatLoadsAfterItsSheetStillMovesTheMap() async throws {
        let host = "map-late-pin-tests.invalid"
        let regionKey = try Server.parse(host).get().storage.key(.mapRegion)
        UserDefaults.standard.removeObject(forKey: regionKey)
        defer { UserDefaults.standard.removeObject(forKey: regionKey) }
        let store = try Self.store(host, backend: Backend(places: [Self.inView]))
        Self.hideStations(in: store)
        let window = try Self.windowShowing(store)
        defer { window.isHidden = true }

        let start = store.controller.region.center
        store.select(.location(1))
        store.selectionSheetDidFit(300, showing: nil)
        #expect(store.pins.isEmpty)

        try await waitUntil { abs(store.controller.region.center.longitude - start.longitude) > 0.0001 }
        #expect(store.pins.map(\.id) == [.location(1)])
    }

    @Test func closingAPanelLeavesTheMapWhereItIs() async throws {
        let store = try Self.store("map-camera-tests.invalid", backend: Backend(places: []))
        let window = try Self.windowShowing(store)
        defer { window.isHidden = true }

        let start = store.controller.region.center
        store.select(.location(1))
        store.selectionSheetDidFit(300, showing: start)
        try await waitUntil { abs(store.controller.region.center.longitude - start.longitude) > 0.0001 }
        try await Task.sleep(for: .milliseconds(600))
        let placed = store.controller.region.center

        store.select(nil)
        try await Task.sleep(for: .milliseconds(600))
        #expect(abs(store.controller.region.center.longitude - placed.longitude) < 0.0001)
    }

    @Test func aClosingToolKeepsItsContentUntilAStationOpens() throws {
        let store = try Self.store("map-tool-closing-tests.invalid", backend: Backend(places: []))
        store.arrange(MapArrangement(sidePanel: Self.sidePanel))
        store.panel = .trails
        store.panel = nil
        #expect(store.presentedPanel == .trails)
        store.select(.location(501))
        #expect(store.presentedPanel == nil)
    }

    @Test func measuringOnAHalfFoldedDuoUsesOneSideOfTheFold() throws {
        let store = try Self.store("map-fold-tests.invalid", backend: Backend(places: []))
        let folded = UIEdgeInsets(top: 0, left: 496, bottom: 0, right: 0)
        store.arrange(MapArrangement(sidePanel: folded, foldedSides: folded))
        store.panel = .layers

        store.startMeasuring()
        #expect(store.panel == nil)
        #expect(store.coveredSides == folded)
        store.measure.clear()
        #expect(store.coveredSides == .zero)
    }

    @Test func theSidePanelCoversTheMapOnlyWhileSomethingIsOpen() throws {
        let store = try Self.store("map-sides-tests.invalid", backend: Backend(places: []))
        store.arrange(MapArrangement(sidePanel: Self.sidePanel))
        #expect(store.coveredSides == .zero)

        store.panel = .filters
        #expect(store.coveredSides == Self.sidePanel)
        store.select(.location(501))
        #expect(store.coveredSides == Self.sidePanel)
        store.arrange(MapArrangement())
        #expect(store.coveredSides == .zero)
        store.select(nil)
        #expect(store.coveredSides == .zero)
    }
}
