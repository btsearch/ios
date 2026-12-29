import Foundation

extension TowerbirdService {
    func history(stationID: Int, cursor: String?) async throws -> Page<HistoryItem> {
        var query: [URLQueryItem] = [URLQueryItem(name: "limit", value: "25")]
        query.add("cursor", cursor)
        return try await api.page(Endpoint(.get, "/stations/\(stationID)/history", query: query), as: HistoryItem.self)
    }
}
