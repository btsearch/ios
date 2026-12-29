import Foundation
import MapKit
import Observation

@MainActor
@Observable
final class ObservedMap {
    let layers: ObservedLayers
    let ownTiles: OwnTilesKeeper
    let trails: TrailsStore
    let estimatedSites: EstimatedSitesStore
    let coverage: CoverageStore

    @ObservationIgnored var selectedSiteID: () -> Int? = { nil }
    @ObservationIgnored var closeSite: () -> Void = {}
    @ObservationIgnored var onCoverageChange: () -> Void = {}
    @ObservationIgnored private let catalog: Catalog
    @ObservationIgnored private var visible: BBox?
    @ObservationIgnored private var wasOwnDataAvailable: Bool?
    @ObservationIgnored private var coveredPlace: CoveragePlace?
    @ObservationIgnored private var isTornDown = false
    @ObservationIgnored private var failureObserver: (any NSObjectProtocol)?

    init(
        service: TowerbirdService,
        catalog: Catalog,
        records: RecordCache,
        server: Server,
        auth: AuthManager,
        shared: SharedFilterState,
        preferences: ObservedPreferences = .load()
    ) {
        let api = server.apiURL
        self.catalog = catalog
        let layers = ObservedLayers(catalog: catalog, server: server, auth: auth, preferences: preferences)
        self.layers = layers
        let ownTiles = OwnTilesKeeper(auth: auth, api: api)
        self.ownTiles = ownTiles
        let estimatedSites = EstimatedSitesStore(service: service, catalog: catalog)
        self.estimatedSites = estimatedSites
        let coverage = CoverageStore(layers: layers, estimatedSites: estimatedSites, ownTiles: ownTiles, catalog: catalog, records: records, api: api)
        self.coverage = coverage
        trails = TrailsStore(layers: layers, ownTiles: ownTiles, catalog: catalog, shared: shared, api: api)
        trails.isCoverageShown = { [coverage] in coverage.shown != nil }
        estimatedSites.onOwnDataRefused = { [layers] in layers.ownDataWasRefused() }
        layers.lacksToken = { [weak ownTiles] in ownTiles?.lacksToken ?? false }
        ownTiles.onRefused = { [layers] in layers.ownDataWasRefused() }
        estimatedSites.onCoveredChange = { [weak coverage] in coverage?.stationsDidChange() }
        layers.onCoverageChange = { [weak self, weak layers, weak coverage, estimatedSites] in
            estimatedSites.cover(layers?.coverage?.place.siteID)
            coverage?.update()
            self?.onCoverageChange()
        }
        estimatedSites.cover(layers.coverage?.place.siteID)
    }

    func start(filters: @escaping @MainActor () -> MapFilters) {
        trails.activeFilters = filters
        filtersDidChange(filters())
        failureObserver = NotificationCenter.default.addObserver(forName: MapNetwork.tileFailed, object: nil, queue: .main) { [weak self] note in
            guard let refusal = MapNetwork.failure(in: note)?.ownTileRefusal else { return }
            MainActor.assumeIsolated { self?.ownTiles.tileWasRefused(refusal) }
        }
        watch()
    }

    var showsEstimatedSites: Bool { layers.preferences.showsEstimatedSites && layers.observations == .on }

    var estimatedSitesOverflow: EstimatedSitesOverflow? { showsEstimatedSites ? estimatedSites.overflow : nil }

    var estimatedSitesFailed: Bool { showsEstimatedSites && estimatedSites.isFailed && !estimatedSites.isLoading }

    var hasFailedLoads: Bool { trails.status == .failed || estimatedSites.isFailed || ownTiles.lacksToken || coverage.isFailed }

    var drawsMeasurements: Bool { trails.layer != nil || coverage.layer != nil }

    private var needsOwnTiles: Bool {
        layers.isOwnDataAvailable && (trails.wantsOwnTiles || (showsEstimatedSites && drawsOwnCoverage))
    }

    private var drawsOwnCoverage: Bool {
        (coverage.shown?.station?.place ?? layers.coverage?.place)?.isMine == true
    }

    func offersCoverage(of station: EstimatedStation) -> Bool {
        !station.cells.isEmpty
            && catalog.showsMeasurements(in: catalog.countryCode(of: station))
            && canDrawCoverage(of: station)
    }

    func canDrawCoverage(of station: EstimatedStation) -> Bool {
        !station.isMine || layers.isOwnDataAvailable
    }

    func coveredStation(at point: EstimatedPoint) -> EstimatedStation? {
        let offered = ([point.lead] + point.stations).filter(offersCoverage)
        return offered.first { coverage.isShown(CoveragePlace($0)) } ?? offered.first
    }

    func cover(_ station: EstimatedStation) {
        if !layers.preferences.showsEstimatedSites { setEstimatedSitesShown(true) }
        estimatedSites.cover(station)
    }

    func setTrailsShown(_ shown: Bool) {
        layers.setTrailsShown(shown)
        if shown { ownTiles.retry() }
    }

    func setMyTrailsShown(_ shown: Bool) {
        layers.setMyTrailsShown(shown)
        if shown { ownTiles.retry() }
    }

    func setEstimatedSitesShown(_ shown: Bool) {
        layers.setEstimatedSitesShown(shown)
        if shown { ownTiles.retry() }
        scheduleEstimatedSites(after: .zero)
    }

    func regionDidChange(_ region: MKCoordinateRegion, zoom: Double) {
        visible = BBox(region: region)
        trails.regionDidChange(zoom: zoom)
        coverage.regionDidChange(zoom: zoom)
        scheduleEstimatedSites(after: InputPause.mapMove)
    }

    func selectionDidChange(_ selection: MapSelection?) {
        if case let .estimatedSite(id) = selection {
            estimatedSites.hold(id)
        } else {
            estimatedSites.release()
        }
    }

    func filtersDidChange(_ filters: MapFilters) {
        estimatedSites.setFilter(EstimatedSiteFilter(filters))
    }

    func catalogDidLoad() {
        estimatedSites.catalogDidChange()
        coverage.stationsDidChange()
        scheduleEstimatedSites(after: .zero)
    }

    func retry() {
        if trails.status == .failed { trails.retry() }
        estimatedSites.retry()
        ownTiles.retry()
        coverage.retry()
    }

    func accountDidChange() {
        ownTiles.accountDidChange()
        layers.accountDidChange()
        estimatedSites.accountDidChange()
        if let id = selectedSiteID(), estimatedSites.site(id) == nil { closeSite() }
        scheduleEstimatedSites(after: .zero)
    }

    func tearDown() {
        isTornDown = true
        estimatedSites.cancelAll()
        coverage.cancel()
        ownTiles.keep(false)
        if let failureObserver { NotificationCenter.default.removeObserver(failureObserver) }
    }

    private func watch() {
        guard !isTornDown else { return }
        let (needed, available, covered) = withObservationTracking {
            (needsOwnTiles, layers.isOwnDataAvailable, coverage.shownPlace)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.watch() }
        }
        ownTiles.keep(needed)
        let changed = wasOwnDataAvailable.map { $0 != available } ?? false
        wasOwnDataAvailable = available
        if changed {
            scheduleEstimatedSites(after: .zero)
            coverage.update()
        }
        if covered != coveredPlace {
            coveredPlace = covered
            onCoverageChange()
        }
    }

    private func scheduleEstimatedSites(after delay: Duration) {
        guard showsEstimatedSites else {
            if selectedSiteID() != nil { closeSite() }
            estimatedSites.clear()
            return
        }
        guard let visible else { return }
        estimatedSites.update(visible, includesMine: layers.isOwnDataAvailable, after: delay)
    }
}
