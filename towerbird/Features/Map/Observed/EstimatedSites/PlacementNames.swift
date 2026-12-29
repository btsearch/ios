struct PlacementNames: Hashable, Sendable {
    var register: String?
    var site: String?
}

extension PlacementNames {
    @MainActor
    static func load(for site: EstimatedSite, catalog: Catalog, records: RecordCache) async -> PlacementNames {
        guard case let .snap(snap, _) = site.placement else { return PlacementNames() }
        switch snap {
        case .location:
            return PlacementNames()
        case .registerSite:
            if catalog.officialSources == nil { await catalog.load() }
            return PlacementNames(register: catalog.officialSource(in: site.countryCode)?.shortName)
        case let .estimatedSite(id):
            guard let other = try? await records.observedSites.value(for: id)?.site(isMine: false) else { return PlacementNames() }
            let name = other.operatorId.map { catalog.operatorName($0) }
            return PlacementNames(site: [name, other.title].compactMap { $0 }.joined(separator: " "))
        }
    }
}
