import Foundation
import Observation

@MainActor
@Observable
final class TrailsStore {
    private(set) var attempt = 0
    private(set) var isZoomedOut = false
    private(set) var status = TrailsStatus.shown

    @ObservationIgnored var activeFilters: @MainActor () -> MapFilters = { MapFilters() }
    @ObservationIgnored var isCoverageShown: @MainActor () -> Bool = { false }
    @ObservationIgnored private let layers: ObservedLayers
    @ObservationIgnored private let ownTiles: OwnTilesKeeper
    @ObservationIgnored private let catalog: Catalog
    @ObservationIgnored private let shared: SharedFilterState
    @ObservationIgnored private let api: URL

    init(layers: ObservedLayers, ownTiles: OwnTilesKeeper, catalog: Catalog, shared: SharedFilterState, api: URL) {
        self.layers = layers
        self.ownTiles = ownTiles
        self.catalog = catalog
        self.shared = shared
        self.api = api
    }

    var pick: TrailsPick? {
        let switches = TrailSwitches(
            showsTrails: layers.preferences.showsTrails,
            observationsOn: layers.observations == .on,
            isCoverageShown: isCoverageShown(),
            mine: layers.preferences.showsMyTrails,
            mineOffered: layers.offersOwnData,
            mineAvailable: layers.areOwnTilesAvailable
        )
        guard switches.showsTrails, switches.observationsOn, !switches.isCoverageShown else { return nil }
        let filters = activeFilters()
        let countries = shared.countriesOnMap
        let options = FilterOptions(catalog: catalog, countriesOnMap: countries, filters: filters, source: .database)
        let scene = TrailScene(
            networks: options.trailNetworks,
            picked: layers.trailsNetworkID,
            filters: filters,
            countryCodes: countries,
            bands: catalog.bands,
            sharesObservations: catalog.sharesObservations
        )
        return TrailsPick.make(switches, scene: scene)
    }

    var content: TrailsContent? {
        guard let content = pick?.content else { return nil }
        guard case var .legend(legend) = content else { return content }
        legend.isZoomedOut = isZoomedOut
        legend.status = status
        return .legend(legend)
    }

    var layer: TrailsLayer? {
        TrailsLayer.drawn(pick, api: api, attempt: attempt, ownTilesReady: ownTiles.isReady, ownReloads: ownTiles.reloads)
    }

    var wantsOwnTiles: Bool { pick?.content.legend?.isMine == true }

    var privateCountries: PrivateCountries? {
        PrivateCountries(shared.countriesOnMap, sharesObservations: catalog.sharesObservations)
    }

    func regionDidChange(zoom: Double) {
        let zoomedOut = zoom < TrailsLayer.minZoom
        if zoomedOut != isZoomedOut { isZoomedOut = zoomedOut }
    }

    func statusDidChange(_ status: TrailsStatus) {
        if self.status != status { self.status = status }
    }

    func pickNetwork(_ operatorID: Int) {
        layers.pickTrailsNetwork(operatorID)
    }

    func retry() {
        attempt += 1
    }
}
