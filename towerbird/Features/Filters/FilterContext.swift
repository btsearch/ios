import SwiftUI

@MainActor
struct FilterContext {
    struct Register {
        let name: String
        let bandLabels: [OfficialBandLabel]?
        let coversEveryCountry: Bool
    }

    struct Licensees {
        let isOffered: Bool
        let all: () -> [Licensee]
        let selection: Binding<Set<Int>>
        let load: () -> Void
    }

    let filters: Binding<MapFilters>
    let source: MapFilters.Source
    let defaultStatuses: Set<StationStatus>
    let countriesOnMap: [String]
    var register: Register?
    var licensees: Licensees?
    var summary: (() -> MapSummary)?

    var activeCount: Int {
        var shown = filters.wrappedValue
        shown.source = source
        let licenseeFilter = licensees.map { $0.isOffered && !$0.selection.wrappedValue.isEmpty } == true ? 1 : 0
        return shown.activeCount(defaultStatuses: defaultStatuses) + licenseeFilter
    }

    func reset() {
        filters.wrappedValue.reset(statuses: defaultStatuses)
        licensees?.selection.wrappedValue = []
    }

    func options(catalog: Catalog) -> FilterOptions {
        FilterOptions(catalog: catalog, countriesOnMap: countriesOnMap, filters: filters.wrappedValue, source: source, registerBandLabels: register?.bandLabels)
    }
}
