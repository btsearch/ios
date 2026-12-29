import CoreLocation
import Testing
@testable import towerbird

@MainActor
struct MapRoutingTests {
    private static func app(_ host: String) throws -> AppModel {
        AppModel(server: try Server.parse(host).get())
    }

    private static func widen(_ app: AppModel) {
        app.window.sizeDidChange(to: CGSize(width: 1210, height: 834))
        app.window.classesDidChange(isRegular: true)
    }

    @Test func aRequestFromAnotherTabBringsTheMapUp() throws {
        let app = try Self.app("routing-tab-tests.invalid")
        app.mapPages.path = [.user(username: "anna")]
        app.stationsPages.path = [.station(.database(1))]
        app.select(.stations)

        app.showOnMap(.matches("Katowice"))

        #expect(app.isMapVisible)
        #expect(app.mapStore.filters.query == "Katowice")
        #expect(app.stationsPages.picked == .station(.database(1)))
    }

    @Test func aWideSearchKeepsItsPlacesOverTheLiveMapAndHandsItsMatchesToTheMapTab() throws {
        let app = try Self.app("routing-search-tests.invalid")
        Self.widen(app)
        app.select(.search)

        app.showOnMap(.place(CLLocationCoordinate2D(latitude: 50.24, longitude: 19.02), framing: .point, marksPoint: true))
        #expect(app.selectedTab == .search)
        #expect(app.isMapVisible)

        app.showOnMap(.matches("Katowice"))
        #expect(app.selectedTab == .map)
    }

    @Test func aStationOpenedFromSearchMovesToTheMapTabInANarrowWindow() throws {
        let app = try Self.app("routing-search-fold-tests.invalid")
        Self.widen(app)
        app.select(.search)
        app.mapStore.openStation(1, at: 501, from: .search)

        app.window.sizeDidChange(to: CGSize(width: 402, height: 874))
        app.window.classesDidChange(isRegular: false)
        app.liveSearchDidChange()

        #expect(app.selectedTab == .map)
        #expect(app.showsMapSelection)
    }

    @Test func aStationWithoutAPlaceLeavesTheReaderWhereTheyAre() throws {
        let app = try Self.app("routing-place-tests.invalid")
        app.select(.stations)
        var fields = StationTestFixtures.station()
        fields["location"] = nil

        app.showOnMap(.coverage(try StationTestFixtures.decode(fields)))

        #expect(app.selectedTab == .stations)
    }

    @Test func pagesOpenInsideTheStationOnTheMapAndOtherwiseOverTheMap() throws {
        let app = try Self.app("routing-push-tests.invalid")
        app.push(.user(username: "anna"))
        #expect(app.mapPages.path == [.user(username: "anna")])
        app.mapPages.path = []

        app.mapStore.openStation(1, at: 501, from: .pin)
        app.push(.station(.database(2)))

        #expect(app.mapStore.sheetPages.path == [.station(.database(2))])
        #expect(app.mapStore.isSheetExpanded)
        #expect(app.isMapVisible)
    }

    @Test func coverageOpensBesideAnOpenStationAndClosesItWhereItWouldCoverTheMap() throws {
        let app = try Self.app("routing-coverage-tests.invalid")
        var fields = StationTestFixtures.station()
        fields["location"] = ["id": 501, "latitude": 50.24, "longitude": 19.02] as [String: Any]
        let station: Station = try StationTestFixtures.decode(fields)
        app.mapStore.arrange(MapLayout(window: .wide).arrangement(in: MapSpace()))
        app.mapStore.openStation(station.id, at: 501, from: .pin)

        app.showOnMap(.coverage(station, cellID: 7))
        #expect(app.mapStore.selection == .location(501))
        #expect(app.mapStore.observed.layers.coverage?.cellID == 7)

        app.mapStore.arrange(MapLayout().arrangement(in: MapSpace()))
        app.showOnMap(.coverage(station))
        #expect(app.mapStore.selection == nil)
    }

    @Test func oneEstimatedStationGrowsIntoItsPageAndOneOfSeveralIsPushedInTheSheet() throws {
        let app = try Self.app("routing-estimated-tests.invalid")
        let store = app.mapStore
        let (first, second) = (Self.estimatedStation(1), Self.estimatedStation(2))
        store.observed.estimatedSites.cover(first)
        store.select(.estimatedSite(1))
        #expect(store.presented?.page?.target == .estimated(1))
        store.observed.estimatedSites.cover(Self.estimatedStation(0, operatorID: 1))
        store.observed.estimatedSites.setFilter(EstimatedSiteFilter(operatorIDs: [1]))
        #expect(store.presented?.page?.target == .estimated(0), "the station is named by another site now")
        store.observed.estimatedSites.setFilter(EstimatedSiteFilter())

        store.select(nil)
        store.observed.estimatedSites.cover(second)
        store.select(.estimatedSite(2))
        #expect(store.presented?.page == nil)
        app.push(.station(.estimated(2)))
        store.selectFromMap(.estimatedSite(1))
        #expect(store.selection == .estimatedSite(2), "both are the same ring")
        #expect(store.sheetPages.path == [.station(.estimated(2))])
        #expect(app.mapPages.path.isEmpty)
    }

    @Test func coverageOpensForAnEstimatedStationTheMapDoesNotDraw() throws {
        let app = try Self.app("routing-estimated-coverage-tests.invalid")
        app.select(.stations)

        app.showOnMap(.estimatedCoverage(Self.estimatedStation(1), cellID: 7))

        #expect(app.isMapVisible)
        #expect(app.mapStore.observed.layers.coverage == CoverageChoice(place: .estimatedSite(id: 1, isMine: false), cellID: 7))
        #expect(app.mapStore.observed.estimatedSites.covered.map(\.id) == [1])
    }

    private static func estimatedStation(_ id: Int, operatorID: Int? = nil) -> EstimatedStation {
        let site = EstimatedSite.fixture(id: id, node: .enb(id), operatorID: operatorID ?? id, latitude: 50.24, longitude: 19.02)
        return EstimatedStation(operatorID: site.operatorId, sites: [site])
    }

    @Test func aRegisterLocationOpensItsStationInThePanelAndKeepsItInANarrowWindow() throws {
        let app = try Self.app("routing-register-tests.invalid")
        let narrow = MapLayout().arrangement(in: MapSpace())
        let wide = MapLayout(window: .wide).arrangement(in: MapSpace())
        app.mapStore.arrange(narrow)
        app.mapStore.select(.register(7))
        app.push(.station(.register(1)))
        #expect(app.mapPages.path == [.station(.register(1))])
        app.mapPages.path = []

        app.mapStore.arrange(wide)
        app.push(.station(.register(2)))
        app.mapStore.arrange(narrow)

        #expect(app.mapPages.path.isEmpty)
        #expect(app.mapStore.sheetPages.path == [.station(.register(2))])
        #expect(app.mapStore.selection == .register(7))
        #expect(app.mapStore.isSheetExpanded)
    }
}
