import Foundation
import Testing
@testable import towerbird

struct TrailsPickTests {
    private static let plus = network(1, "PL")
    private static let play = network(2, "PL")
    private static let vodafone = network(3, "DE")
    private static let on = TrailSwitches(showsTrails: true, observationsOn: true)

    private static func network(_ id: Int, _ country: String) -> Operator {
        Operator(id: id, countryCode: country, brandId: nil, name: "Network \(id)", shortCode: nil, sortPriority: id, primaryPlmn: nil, conventions: nil, links: [], plmns: nil)
    }

    private static func band(_ id: Int, mhz: Int?) -> Band {
        Band(id: id, rat: .lte, code: nil, number: nil, name: "Band \(id)", labelMhz: mhz, duplex: nil, variant: nil)
    }

    private static func scene(
        _ networks: [Operator] = [plus, play],
        picked: Int? = nil,
        filters: MapFilters = MapFilters(),
        countries: [String] = ["PL"],
        bands: [Band] = [],
        privateCountries: Set<String> = []
    ) -> TrailScene {
        TrailScene(networks: networks, picked: picked, filters: filters, countryCodes: countries, bands: bands) { code in
            code.map { !privateCountries.contains($0) } ?? true
        }
    }

    @Test
    func nothingShowsWhileTrailsOrMeasurementsAreOff() {
        #expect(TrailsPick.make(TrailSwitches(showsTrails: false, observationsOn: true), scene: Self.scene()) == nil)
        #expect(TrailsPick.make(TrailSwitches(showsTrails: true, observationsOn: false), scene: Self.scene()) == nil)
        #expect(TrailsPick.make(TrailSwitches(showsTrails: true, observationsOn: true, isCoverageShown: true), scene: Self.scene()) == nil)
    }

    @Test
    func theSavedPickWinsThenTheFilteredNetworkThenTheFirst() {
        var filters = MapFilters()
        filters.operatorIDs = [2]
        #expect(TrailsPick.make(Self.on, scene: Self.scene(picked: 1, filters: filters))?.content.legend?.shown.id == 1)
        #expect(TrailsPick.make(Self.on, scene: Self.scene(picked: 9, filters: filters))?.content.legend?.shown.id == 2)
        #expect(TrailsPick.make(Self.on, scene: Self.scene())?.content.legend?.shown.id == 1)
    }

    @Test
    func noNetworksOrOnlyPrivateCountriesLeaveAGap() {
        #expect(TrailsPick.make(Self.on, scene: Self.scene([]))?.content == .gap(.noNetworks))
        #expect(TrailsPick.make(Self.on, scene: Self.scene(privateCountries: ["PL"]))?.content == .gap(.allPrivate))
    }

    @Test
    func aNetworkOfAPrivateCountryIsShownAsPrivate() throws {
        let scene = Self.scene([Self.vodafone, Self.plus], countries: ["DE", "PL"], privateCountries: ["DE"])
        let legend = try #require(TrailsPick.make(Self.on, scene: scene)?.content.legend)
        #expect(legend.shown.id == 3)
        #expect(legend.isPrivate)
        #expect(legend.note == .isPrivate)
    }

    @Test
    func technologiesFollowTheFiltersInTheLegendsOrder() throws {
        var filters = MapFilters()
        filters.rats = [.gsm, .nr]
        #expect(try #require(TrailsPick.make(Self.on, scene: Self.scene(filters: filters))?.content.legend).rats == [.nr, .gsm])
    }

    @Test
    func bandLabelsBecomeBandIDsAndUnknownKeepsSquaresOfNoBand() {
        let bands = [Self.band(1, mhz: 1800), Self.band(2, mhz: 2100), Self.band(3, mhz: 1800), Self.band(4, mhz: nil)]
        #expect(TrailsPick.bands(labels: [], from: bands) == nil)
        #expect(TrailsPick.bands(labels: [1800], from: bands) == TrailBands(bandIDs: [1, 3], includesUnknown: false))
        #expect(TrailsPick.bands(labels: [MapFilters.unknownBand], from: bands) == TrailBands(bandIDs: [], includesUnknown: true))
        #expect(TrailsPick.bands(labels: [2100, MapFilters.unknownBand], from: bands) == TrailBands(bandIDs: [2], includesUnknown: true))
    }

    @Test
    func privateCountriesAreSomeOrAllOfThoseOnScreen() {
        let shares: (String?) -> Bool = { $0 != "DE" }
        #expect(PrivateCountries([], sharesObservations: shares) == nil)
        #expect(PrivateCountries(["PL"], sharesObservations: shares) == nil)
        #expect(PrivateCountries(["PL", "DE"], sharesObservations: shares) == .some)
        #expect(PrivateCountries(["DE"], sharesObservations: shares) == .all)
    }

    @Test
    func notesFollowTheWebsOrder() {
        let legend = TrailsLegend(networks: [Self.plus], shown: Self.plus)
        #expect(legend.note == nil)
        var noneHere = legend
        noneHere.status = .noneHere
        #expect(noneHere.note == .noneHere)
        var failed = legend
        failed.status = .failed
        #expect(failed.note == .failed)
        failed.isPrivate = true
        #expect(failed.note == .isPrivate)
        failed.isZoomedOut = true
        #expect(failed.note == .zoomedOut)
    }

    @Test
    func levelRowsKeepTheFilteredTechnologiesNRAndLTEFirst() {
        let legend = TrailsLegend(networks: [Self.plus], shown: Self.plus)
        #expect(legend.levelRows == [[.nr, .lte], [.umts], [.gsm]])
        #expect(TrailsLegend(networks: [Self.plus], shown: Self.plus, rats: [.gsm, .umts]).levelRows == [[.umts], [.gsm]])
        #expect(TrailsLegend(networks: [Self.plus], shown: Self.plus, rats: [.lte]).levelRows == [[.lte]])
    }

    @Test
    func onlyTrailTilesOfTheShownNetworkCountAsItsFailures() throws {
        func key(_ address: String) throws -> String? {
            TrailsLayer.failedSourceKey(of: try #require(URL(string: address)))
        }
        #expect(try key("https://bts.example.org/api/v2/observed/trails/tilejson?operatorIds=1") == "1")
        #expect(try key("https://bts.example.org/api/v2/observed/trails/12/2200/1300?operatorIds=1&rats=lte") == "1")
        #expect(try key("https://bts.example.org/api/v2/observed/trails/mine/12/2200/1300?operatorIds=1") == "mine:1")
        #expect(try key("https://bts.example.org/api/v2/observed/coverage/12/2200/1300?observedCellIds=1") == nil)
        #expect(try key("https://tiles.example.org/12/2200/1300.pbf") == nil)
        let layer = TrailsLayer(tileJSON: try #require(URL(string: "https://bts.example.org/api/v2/observed/trails/tilejson?operatorIds=7")), rats: [], bands: nil)
        #expect(layer.sourceKey == "7")
    }

    @Test
    func myTrailsAreOfferedOnlyToASessionThatMayHoldThem() throws {
        let offered = TrailSwitches(showsTrails: true, observationsOn: true, mine: true, mineOffered: true, mineAvailable: true)
        let mine = try #require(TrailsPick.make(offered, scene: Self.scene())?.content.legend)
        #expect(mine.isMine)
        #expect(mine.myTrailsSwitch == true)

        let off = TrailSwitches(showsTrails: true, observationsOn: true, mine: false, mineOffered: true, mineAvailable: true)
        let everyones = try #require(TrailsPick.make(off, scene: Self.scene())?.content.legend)
        #expect(!everyones.isMine)
        #expect(everyones.myTrailsSwitch == false)

        let guest = TrailSwitches(showsTrails: true, observationsOn: true, mine: true)
        let notOffered = try #require(TrailsPick.make(guest, scene: Self.scene())?.content.legend)
        #expect(!notOffered.isMine)
        #expect(notOffered.myTrailsSwitch == nil)
    }

    @Test
    func refusedOrPrivateOwnTrailsFallBackToEveryones() throws {
        let refused = TrailSwitches(showsTrails: true, observationsOn: true, mine: true, mineOffered: true, mineAvailable: false)
        let legend = try #require(TrailsPick.make(refused, scene: Self.scene())?.content.legend)
        #expect(!legend.isMine)
        #expect(legend.myTrailsSwitch == false)

        let offered = TrailSwitches(showsTrails: true, observationsOn: true, mine: true, mineOffered: true, mineAvailable: true)
        let inPrivate = try #require(TrailsPick.make(offered, scene: Self.scene([Self.vodafone, Self.plus], countries: ["DE", "PL"], privateCountries: ["DE"]))?.content.legend)
        #expect(!inPrivate.isMine)
        #expect(inPrivate.myTrailsSwitch == nil)
    }

    @Test
    func ownTrailsUseTheirOwnTilesWithoutTheBandFilter() throws {
        let api = try #require(URL(string: "https://bts.example.org/api/v2"))
        let bands = TrailBands(bandIDs: [3], includesUnknown: false)
        let mine = TrailsLegend(networks: [Self.plus], shown: Self.plus, isMine: true, myTrailsSwitch: true, rats: [.lte])
        let own = TrailsLayer(legend: mine, bands: bands, api: api, attempt: 2)
        #expect(own.tileJSON.absoluteString == "https://bts.example.org/api/v2/observed/trails/mine/tilejson?operatorIds=1")
        #expect(own.isMine)
        #expect(own.bands == nil)
        #expect(own.rats == [.lte])
        #expect(own.attempt == 2)
        #expect(own.sourceKey == "mine:1")

        let everyones = TrailsLayer(legend: TrailsLegend(networks: [Self.plus], shown: Self.plus), bands: bands, api: api, attempt: 0)
        #expect(everyones.tileJSON.absoluteString == "https://bts.example.org/api/v2/observed/trails/tilejson?operatorIds=1")
        #expect(everyones.bands == bands)
        #expect(everyones.sourceKey == "1")
    }

    @Test
    func ownTrailsWaitForTheirTokenAndReloadWithIt() throws {
        let api = try #require(URL(string: "https://bts.example.org/api/v2"))
        let offered = TrailSwitches(showsTrails: true, observationsOn: true, mine: true, mineOffered: true, mineAvailable: true)
        let mine = TrailsPick.make(offered, scene: Self.scene())

        #expect(TrailsLayer.drawn(mine, api: api, attempt: 1, ownTilesReady: false, ownReloads: 0) == nil)
        let ready = try #require(TrailsLayer.drawn(mine, api: api, attempt: 1, ownTilesReady: true, ownReloads: 2))
        #expect(ready.isMine)
        #expect(ready.attempt == 3)

        let everyones = TrailsPick.make(Self.on, scene: Self.scene())
        #expect(TrailsLayer.drawn(everyones, api: api, attempt: 0, ownTilesReady: false, ownReloads: 0)?.isMine == false)
    }
}
