import Foundation

extension TowerbirdService {
    func stations(_ wanted: StationsQuery, cursor: String?) async throws -> Page<Station> {
        var query = wanted.filters.databaseQuery(bandIDs: wanted.bandIDs)
        query.add("q", wanted.filters.searchText)
        if let coordinate = wanted.coordinate { query.add(coordinate) }
        query.add("sort", wanted.sort.apiValue)
        query.add("include", "operator,location.region,cells")
        query.add("limit", "40")
        query.add("cursor", cursor)
        return try await api.page(Endpoint(.get, wanted.path, query: query), as: Station.self)
    }
}
