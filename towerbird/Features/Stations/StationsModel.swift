import CoreLocation
import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class StationsModel {
    static let defaultStatuses: Set<StationStatus> = [.active, .awaitingCells]

    let browsing: StationsList
    let searching: StationsList
    var statuses = StationsModel.defaultStatuses
    var browsingSort: StationSort {
        didSet { UserDefaults.standard.set(browsingSort.rawValue, forKey: sortKey) }
    }
    var searchText = "" {
        didSet { Self.textDidChange(from: oldValue.apiSearchText, to: searchText.apiSearchText, in: searching) }
    }

    private let catalog: Catalog
    private let location: LocationProvider
    private let shared: SharedFilterState
    private let sortKey: String

    init(server: Server, service: TowerbirdService, catalog: Catalog, location: LocationProvider, filters shared: SharedFilterState) {
        browsing = StationsList(service: service, textSource: .mapQuery)
        searching = StationsList(service: service, textSource: .typed)
        sortKey = server.storage.key(.stationsSort)
        browsingSort = StationSort(rawValue: UserDefaults.standard.string(forKey: sortKey) ?? "") ?? .nearest
        self.catalog = catalog
        self.location = location
        self.shared = shared
        shared.observeMain { [weak self] old in
            guard let self else { return }
            Self.textDidChange(from: old.searchText, to: self.shared.main.searchText, in: browsing)
        }
    }

    var filters: MapFilters {
        get {
            var filters = shared.main
            filters.statuses = statuses
            return filters
        }
        set {
            statuses = newValue.statuses
            var filters = newValue
            filters.statuses = shared.main.statuses
            shared.main = filters
        }
    }

    var filterContext: FilterContext {
        FilterContext(
            filters: Binding(get: { self.filters }, set: { self.filters = $0 }),
            source: .database,
            defaultStatuses: Self.defaultStatuses,
            countriesOnMap: shared.countriesOnMap
        )
    }

    private var hasLocation: Bool { !location.isUnavailable }

    private func filters(for list: StationsList) -> MapFilters {
        var shown = filters
        if list.textSource == .typed { shown.query = searchText }
        return shown
    }

    private static func textDidChange(from old: String, to new: String, in list: StationsList) {
        if old.isEmpty, !new.isEmpty { list.textSort = .relevance }
    }

    func hasText(_ list: StationsList) -> Bool {
        !filters(for: list).searchText.isEmpty
    }

    func lacksBands(_ list: StationsList) -> Bool {
        filters(for: list).bandIDs(from: catalog.bands) == nil
    }

    func query(for list: StationsList) -> StationsQuery? {
        query(filters(for: list), textSort: list.textSort, anchoredAt: list.loadedAt)
    }

    private func query(_ filters: MapFilters, textSort: StationSort, anchoredAt loadedAt: CLLocation?) -> StationsQuery? {
        guard let bandIDs = filters.bandIDs(from: catalog.bands) else { return nil }
        let hasText = !filters.searchText.isEmpty
        let sort = (hasText ? textSort : browsingSort).applicable(hasText: hasText, hasLocation: hasLocation)
        guard sort.field == .nearest else { return StationsQuery(filters: filters, bandIDs: bandIDs, order: .sorted(sort)) }
        guard let here = location.location else { return nil }
        let anchor = StationsQuery.anchor(loadedAt: loadedAt, here: here)
        return StationsQuery(filters: filters, bandIDs: bandIDs, order: .nearest(latitude: anchor.latitude, longitude: anchor.longitude))
    }

    func sortFields(for list: StationsList) -> [StationSort.Field] {
        StationSort.Field.offered(hasText: hasText(list), hasLocation: hasLocation)
    }

    func pick(_ field: StationSort.Field, from current: StationSort, in list: StationsList) {
        let picked = current.picking(field)
        if hasText(list) {
            list.textSort = picked
        } else {
            browsingSort = picked
        }
    }

    func reuseBrowsingResults() {
        guard let loaded = browsing.loadedQuery, searching.loadedQuery != loaded,
              query(filters(for: searching), textSort: searching.textSort, anchoredAt: browsing.loadedAt) == loaded else { return }
        searching.adopt(browsing)
    }

    @discardableResult
    func load(_ wanted: StationsQuery, into list: StationsList) async -> String? {
        guard wanted != list.loadedQuery else { return nil }
        if let pause = wanted.pause(after: list.loadedQuery, typed: list.textSource == .typed) {
            try? await Task.sleep(for: pause)
            guard !Task.isCancelled else { return nil }
        }
        return await list.load(wanted)
    }

    @discardableResult
    func reload(_ list: StationsList) async -> String? {
        guard let wanted = query(for: list) else { return nil }
        return await list.load(wanted)
    }
}
