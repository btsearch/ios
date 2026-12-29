import Foundation
import Observation
import os

@MainActor
@Observable
final class EstimatedStationModel: StationPanelModel {
    enum Record: Equatable {
        case shown(EstimatedPoint, EstimatedStation)
        case split([EstimatedStation], before: EstimatedPoint?)
        case gone
    }

    let scroll = StationScroll()

    private(set) var siteID: Int
    private(set) var record: LoadState<Record>
    private(set) var cells: LoadState<[MeasuredCell]> = .loading
    private(set) var linkedStation: Station?
    private(set) var placementNames = PlacementNames()
    private(set) var isSwitchedOff = false
    var actionError: String?

    var tab = EstimatedStationTab.details {
        didSet { if tab != oldValue { collapsedGroups = [] } }
    }
    var collapsedGroups: Set<CellGroup.Key> = []
    var openedCell: MeasuredCell?

    @ObservationIgnored private var namedPlacement: EstimatedSite.Placement?
    @ObservationIgnored private var lastPoint: EstimatedPoint?
    @ObservationIgnored private var known: EstimatedSite?
    @ObservationIgnored private var cellsQuery: MeasuredCellsQuery?
    @ObservationIgnored private var isWatchingAccount = false

    init(siteID: Int, cached: EstimatedPoint?) {
        self.siteID = siteID
        guard let cached, let station = cached.station(ofSite: siteID) else {
            record = .loading
            return
        }
        record = .loaded(.shown(cached, station))
        lastPoint = cached
        known = station.sites.first { $0.id == siteID }
    }

    private var station: EstimatedStation? {
        guard case let .shown(_, station) = record.value else { return nil }
        return station
    }

    func startOver() {
        tab = .details
        collapsedGroups = []
        openedCell = nil
        scroll.startOver()
    }

    func registerName(catalog: Catalog) -> String { catalog.sharedRegisterName }

    func load(service: TowerbirdService, catalog: Catalog, records: RecordCache) async {
        await loadAll(catalog: catalog, records: records, refresh: false)
    }

    func reload(service: TowerbirdService, catalog: Catalog, records: RecordCache, signedIn: Bool) async {
        let failure = await loadAll(catalog: catalog, records: records, refresh: true)
        if let failure, record.value != nil, !isSwitchedOff { actionError = failure.localizedDescription }
    }

    func reloadCells(using app: AppModel) async {
        await loadCells(records: app.records, refresh: true)
    }

    @discardableResult
    private func loadAll(catalog: Catalog, records: RecordCache, refresh: Bool) async -> Error? {
        watchAccount(catalog: catalog, records: records)
        async let shownCells: Void = loadCells(records: records, refresh: refresh)
        let failure = await loadStation(records: records, refresh: refresh)
        async let linked: Void = loadLinkedStation(records: records, refresh: refresh)
        async let names: Void = loadPlacementNames(catalog: catalog, records: records)
        await shownCells
        if let station, MeasuredCellsQuery.sites(station.siteIDs) != cellsQuery { await loadCells(records: records, refresh: refresh) }
        await linked
        await names
        return failure
    }

    private func loadStation(records: RecordCache, refresh: Bool) async -> Error? {
        record = record.retrying
        let account = records.accountRevision
        let finder = EstimatedStationFinder(records: records, known: known, before: lastPoint, refresh: refresh)
        let id = siteID
        do {
            let found = try await finder.find(id)
            if account == records.accountRevision { show(found) }
            return nil
        } catch is CancellationError {
            return nil
        } catch {
            guard account == records.accountRevision else { return nil }
            if case .http(status: 403, code: _, message: _)? = error as? APIError { isSwitchedOff = true }
            record = record.settled(by: .failure(error))
            return error
        }
    }

    private func show(_ found: EstimatedStationFinder.Found) {
        if found.siteID != siteID {
            linkedStation = nil
            placementNames = PlacementNames()
        }
        siteID = found.siteID
        record = .loaded(found.record)
        guard case let .shown(point, station) = found.record else { return }
        lastPoint = point
        known = station.sites.first { $0.id == siteID }
    }

    private func loadCells(records: RecordCache, refresh: Bool) async {
        guard let station else { return }
        let query = MeasuredCellsQuery.sites(station.siteIDs)
        if refresh {
            records.measuredCells.remove(query)
            records.carrierSets.remove(query)
        }
        if query == cellsQuery {
            cells = cells.retrying
        } else {
            cellsQuery = query
            cells = .loading
        }
        guard let result = await LoadState<[MeasuredCell]>.result(of: { try await records.measuredCells.value(for: query) }), query == cellsQuery else { return }
        cells = cells.settled(by: result)
    }

    private func loadLinkedStation(records: RecordCache, refresh: Bool) async {
        guard let id = station?.linked?.stationID else {
            linkedStation = nil
            return
        }
        if refresh { records.stations.remove(id) }
        if linkedStation?.id != id { linkedStation = records.stations.cachedValue(for: id) }
        do {
            let loaded = try await records.stations.value(for: id)
            if station?.linked?.stationID == id { linkedStation = loaded }
        } catch is CancellationError {
            return
        } catch {
            Logger.map.error("Linked station not loaded: \(error.localizedDescription)")
        }
    }

    private func loadPlacementNames(catalog: Catalog, records: RecordCache) async {
        guard let site = station?.named else { return }
        let names = await PlacementNames.load(for: site, catalog: catalog, records: records)
        guard station?.named.placement == site.placement, names != PlacementNames() || site.placement != namedPlacement else { return }
        placementNames = names
        namedPlacement = site.placement
    }

    private func watchAccount(catalog: Catalog, records: RecordCache) {
        guard !isWatchingAccount else { return }
        isWatchingAccount = true
        withObservationTracking {
            _ = records.accountRevision
        } onChange: { [weak self, weak catalog, weak records] in
            Task { @MainActor [weak self, weak catalog, weak records] in
                guard let self, let catalog, let records else { return }
                isWatchingAccount = false
                forgetOwnSites()
                await loadAll(catalog: catalog, records: records, refresh: true)
            }
        }
    }

    private func forgetOwnSites() {
        lastPoint = lastPoint?.sites.forEveryone().point(ofSite: siteID)
        if let lastPoint, let station = lastPoint.station(ofSite: siteID) {
            record = .loaded(.shown(lastPoint, station))
        } else {
            record = .loading
        }
        cellsQuery = nil
        cells = .loading
        openedCell = nil
        linkedStation = nil
    }
}
