import Foundation

extension TowerbirdService {
    static let maxMapLocations = 1500

    func mapLocations(bbox: BBox, filters: MapFilters, bandIDs: [String], includeSectors: Bool = false, listID: String? = nil, limit: Int = TowerbirdService.maxMapLocations) async throws -> Page<MapLocation> {
        var query = filters.databaseQuery(bandIDs: bandIDs)
        query.add("q", filters.searchText)
        query.add("listId", listID)
        query.add("include", includeSectors ? "stations,stations.sectors" : "stations")
        query.add("includeTotal", "true")
        query.add("limit", String(limit))
        query.add("bbox", bbox.query)
        return try await api.page(Endpoint(.get, "/locations", query: query, wait: .failFast), as: MapLocation.self)
    }

    func registerLocations(bbox: BBox, filters: MapFilters, includeSectors: Bool, listID: String? = nil, limit: Int = TowerbirdService.maxMapLocations) async throws -> Page<OfficialLocation> {
        var query = filters.registerQuery()
        query.add("listId", listID)
        query.add("include", includeSectors ? "sites,sites.permits,sites.permits.sectors" : "sites")
        query.add("includeTotal", "true")
        query.add("limit", String(limit))
        query.add("bbox", bbox.query)
        return try await api.page(Endpoint(.get, "/official/locations", query: query, wait: .failFast), as: OfficialLocation.self)
    }
}
