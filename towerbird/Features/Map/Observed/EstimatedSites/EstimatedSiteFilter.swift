import Foundation

struct EstimatedSiteFilter: Equatable {
    var operatorIDs: Set<Int> = []
    var rats: Set<Rat> = []

    func matches(_ site: EstimatedSite) -> Bool {
        if !operatorIDs.isEmpty, !site.operatorIDs.contains(where: operatorIDs.contains) { return false }
        guard !rats.isEmpty else { return true }
        guard let rat = site.node.rat else { return rats.contains(.gsm) || rats.contains(.umts) }
        return rats.contains(rat)
    }

    func drawn(_ loaded: [EstimatedSite], keeping kept: [EstimatedSite]) -> [EstimatedSite] {
        (loaded.filter(matches) + kept).uniqued(by: \.id)
    }
}

extension EstimatedSiteFilter {
    init(_ filters: MapFilters) {
        self.init(operatorIDs: filters.operatorIDs, rats: filters.rats)
    }
}
