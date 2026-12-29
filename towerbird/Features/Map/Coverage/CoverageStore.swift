import CoreLocation
import Observation
import os

@MainActor
@Observable
final class CoverageStore {
    struct Frame {
        let outlines: [CLLocationCoordinate2D]
        let station: CLLocationCoordinate2D
    }

    private enum Source: Equatable {
        case location(Int)
        case sites(Set<Int>)

        func holds(_ place: CoveragePlace) -> Bool {
            switch (self, place) {
            case let (.location(id), .station(_, locationID)): id == locationID
            case let (.sites(ids), .estimatedSite(siteID, _)): ids.contains(siteID)
            default: false
            }
        }
    }

    private enum Cells {
        case loading, failed
        case loaded([MeasuredCell])
    }

    private struct Loaded {
        let source: Source
        var location: Location?
        var cells = Cells.loading
        var stations: [CoverageStation] = []
        var bands: [Int: [CoverageBand]] = [:]
        var marker: CoverageMarker?
    }

    var wedgeMeters = MapLayerPreferences().azimuthLength
    private(set) var isZoomedOut = false
    private var loaded: Loaded?

    @ObservationIgnored var onFit: ((Frame) -> Void)?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var awaitsFit = false
    @ObservationIgnored private var isFramed = false
    @ObservationIgnored private var isFlying = false

    @ObservationIgnored private let layers: ObservedLayers
    @ObservationIgnored private let estimatedSites: EstimatedSitesStore
    @ObservationIgnored private let ownTiles: OwnTilesKeeper
    @ObservationIgnored private let catalog: Catalog
    @ObservationIgnored private let records: RecordCache
    @ObservationIgnored private let api: URL

    init(layers: ObservedLayers, estimatedSites: EstimatedSitesStore, ownTiles: OwnTilesKeeper, catalog: Catalog, records: RecordCache, api: URL) {
        self.layers = layers
        self.estimatedSites = estimatedSites
        self.ownTiles = ownTiles
        self.catalog = catalog
        self.records = records
        self.api = api
    }

    var shown: ShownCoverage? {
        guard let choice = layers.shownCoverage, isAllowed(choice.place) else { return nil }
        guard let loaded, loaded.source.holds(choice.place) else {
            return choice.place.siteID == nil ? ShownCoverage() : nil
        }
        guard let station = loaded.stations.first(where: { $0.isAt(choice.place) }) else {
            return ShownCoverage(content: loaded.location == nil ? content(of: loaded, bands: [], choice: choice) : .empty)
        }
        let bands = loaded.bands[station.id] ?? []
        let tabs = loaded.stations.filter { $0.id == station.id || loaded.bands[$0.id]?.isEmpty == false }
        return ShownCoverage(
            station: station,
            tabs: tabs.count > 1 ? tabs : [],
            content: content(of: loaded, bands: bands, choice: choice),
            isZoomedOut: isZoomedOut
        )
    }

    var layer: CoverageLayer? {
        guard let shown, let station = shown.station, let ready = shown.ready else { return nil }
        let isMine = station.place.isMine
        // A square only knows the cell that served most, so a single cell needs its own tiles
        let cellIDs = ready.cell.map { [$0.id] } ?? ready.band.cells.map(\.id)
        let tileJSON = !isMine || ownTiles.isReady ? ObservedTiles.coverageTileJSON(cellIDs: cellIDs, isMine: isMine, api: api) : nil
        return CoverageLayer(ready, station: station, tileJSON: tileJSON, attempt: isMine ? ownTiles.reloads : 0, wedgeMeters: wedgeMeters)
    }

    // Other stations would hide where the cell's coverage ends
    var loneMarker: CoverageMarker? {
        shown?.ready?.cell == nil ? nil : loaded?.marker
    }

    var frame: Frame? {
        guard isFramed, let shown, let station = shown.station, let ready = shown.ready else { return nil }
        let cells = ready.cell.map { [$0] } ?? ready.band.cells
        return Frame(outlines: cells.flatMap { $0.outline(around: station.coordinate, wedgeMeters: wedgeMeters) }, station: station.coordinate)
    }

    var shownPlace: CoveragePlace? {
        guard let place = layers.shownCoverage?.place, isAllowed(place) else { return nil }
        return place
    }

    var isFailed: Bool {
        guard case .failed = loaded?.cells else { return false }
        return true
    }

    func isShown(_ place: CoveragePlace) -> Bool {
        shown?.station?.isAt(place) ?? (layers.shownCoverage?.place == place)
    }

    func open(_ place: CoveragePlace, cellID: Int? = nil, fits: Bool = true, afterFlight: Bool = false) {
        awaitsFit = fits
        if fits { isFramed = false }
        isFlying = afterFlight
        layers.showCoverage(CoverageChoice(place: place, cellID: cellID))
        ownTiles.retry()
        retry()
        fitIfReady()
    }

    func hide() {
        dropFrame()
        layers.hideCoverage()
    }

    func flightDidEnd() {
        isFlying = false
        fitIfReady()
    }

    func dropFrame() {
        cancelPendingFit()
        isFramed = false
    }

    private func cancelPendingFit() {
        awaitsFit = false
        isFlying = false
    }

    func pickStation(_ place: CoveragePlace) {
        cancelPendingFit()
        layers.changeCoverage { $0 = CoverageChoice(place: place) }
    }

    func pickBand(_ key: BandLabel.Key) {
        guard let ready = shown?.ready, let band = ready.bands.first(where: { $0.id == key }) else { return }
        let cell = ready.cell.flatMap(band.cell(facing:))
        cancelPendingFit()
        layers.changeCoverage {
            $0.band = key
            $0.cellID = cell?.id
        }
    }

    func pickCell(_ cellID: Int?) {
        guard let band = shown?.ready?.band else { return }
        cancelPendingFit()
        layers.changeCoverage {
            $0.band = band.id
            $0.cellID = cellID
        }
        if cellID != nil, isZoomedOut {
            awaitsFit = true
            fitIfReady()
        }
    }

    func showAllCells() {
        dropFrame()
        layers.changeCoverage { $0.cellID = nil }
    }

    func pickMetric(_ metric: CoverageMetric) {
        layers.changeCoverage { $0.metric = metric }
    }

    func regionDidChange(zoom: Double) {
        let zoomedOut = zoom < CoverageLayer.minZoom
        if zoomedOut != isZoomedOut { isZoomedOut = zoomedOut }
    }

    func stationsDidChange() {
        update()
        if let loaded { publish(loaded) }
    }

    func accountDidChange() {
        reload()
    }

    func retry() {
        if isFailed { reload() }
    }

    func update() {
        let source = wantedSource
        guard source != loaded?.source else { return }
        load(source)
    }

    func cancel() {
        loading?.cancel()
    }

    private func reload() {
        guard loaded != nil else { return }
        load(wantedSource)
    }

    private var wantedSource: Source? {
        guard let place = layers.coverage?.place, isAllowed(place) else { return nil }
        switch place {
        case let .station(_, locationID): return .location(locationID)
        case let .estimatedSite(id, _):
            let source = Source.sites(Set(estimatedSites.covered.map(\.id)))
            return source.holds(.estimatedSite(id: id, isMine: false)) ? source : nil
        }
    }

    private func isAllowed(_ place: CoveragePlace) -> Bool {
        guard layers.observations == .on else { return false }
        guard place.siteID != nil else { return true }
        return layers.preferences.showsEstimatedSites && (!place.isMine || layers.isOwnDataAvailable)
    }

    private func content(of loaded: Loaded, bands: [CoverageBand], choice: CoverageChoice) -> ShownCoverage.Content {
        switch loaded.cells {
        case .loading: .loading
        case .failed: .failed
        case .loaded: .init(bands, choice: choice)
        }
    }

    private func load(_ source: Source?) {
        loading?.cancel()
        loading = nil
        guard let source else {
            if loaded != nil { loaded = nil }
            return
        }
        var next = Loaded(source: source)
        if case let .location(id) = source { next.location = records.locations.cachedValue(for: id) }
        if let cells = query(for: next).flatMap({ records.measuredCells.cachedValue(for: $0) }) {
            next.cells = .loaded(cells)
        }
        publish(next)
        guard case .loading = next.cells else { return }
        loading = Task { [weak self] in await self?.fetch(source) }
    }

    private func fetch(_ source: Source) async {
        do {
            if case let .location(id) = source, case let .station(stationID, _) = layers.coverage?.place {
                let location = try await records.location(id, containing: stationID)
                try Task.checkCancellation()
                change { $0.location = location }
            }
            guard let query = loaded.flatMap(query(for:)) else { return }
            let cells = try await records.measuredCells.value(for: query)
            try Task.checkCancellation()
            change { $0.cells = .loaded(cells) }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            change { $0.cells = .failed }
            Logger.map.error("Coverage not loaded: \(error.localizedDescription)")
        }
    }

    private func query(for loaded: Loaded) -> MeasuredCellsQuery? {
        switch loaded.source {
        case let .sites(ids): return .sites(ids)
        case .location:
            guard let location = loaded.location, case let .station(stationID, _) = layers.coverage?.place, location.hasStation(stationID) else { return nil }
            let measured = (location.stations ?? []).filter { $0.sightings != nil }.map(\.id)
            return .stations(measured + [stationID])
        }
    }

    private func change(_ edit: (inout Loaded) -> Void) {
        guard var next = loaded else { return }
        edit(&next)
        publish(next)
    }

    private func publish(_ next: Loaded) {
        var next = next
        if let location = next.location {
            next.stations = CoverageStation.stations(at: location, catalog: catalog)
            next.marker = CoverageMarker(location, catalog: catalog)
        } else {
            let point = estimatedSites.covered.estimatedPoints().first
            next.stations = (point?.stations ?? []).map { CoverageStation($0, catalog: catalog) }
            next.marker = point.map { CoverageMarker($0, catalog: catalog) }
        }
        if case let .loaded(cells) = next.cells {
            next.bands = Dictionary(uniqueKeysWithValues: next.stations.map { station in
                (station.id, CoverageBand.bands(of: cells.filter(station.owns), station: station, catalog: catalog))
            })
        }
        loaded = next
        markOwnIfOwnSiteJoined(next.stations)
        fitIfReady()
    }

    private func markOwnIfOwnSiteJoined(_ stations: [CoverageStation]) {
        guard let place = layers.coverage?.place, let siteID = place.siteID, !place.isMine,
              stations.first(where: { $0.isAt(place) })?.place.isMine == true else { return }
        layers.changeCoverage { $0.place = .estimatedSite(id: siteID, isMine: true) }
    }

    private func fitIfReady() {
        guard awaitsFit, !isFlying, let shown, shown.station != nil else { return }
        switch shown.content {
        case .loading, .failed: return
        case .empty: awaitsFit = false
        case .ready:
            awaitsFit = false
            isFramed = true
            if let frame { onFit?(frame) }
        }
    }
}
