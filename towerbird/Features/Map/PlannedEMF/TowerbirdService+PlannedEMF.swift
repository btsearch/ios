import Foundation

extension TowerbirdService {
    static let plannedEMFPageSize = 1000
    static let plannedEMFMaxPages = 10
    static let plannedEMFMaxRows = plannedEMFPageSize * plannedEMFMaxPages
    static let plannedEMFOperatorIDLimit = 100

    func plannedEMF(bbox: BBox, operatorIDs: Set<Int>) async throws -> (rows: [PlannedEMFMeasurement], total: Int?) {
        let first = try await plannedEMFPage(bbox: bbox, operatorIDs: operatorIDs, offset: 0)
        let total = first.paging?.total
        let pageCount = min(Int((Double(total ?? first.data.count) / Double(Self.plannedEMFPageSize)).rounded(.up)), Self.plannedEMFMaxPages)
        guard pageCount > 1 else { return (first.data, total) }
        let later = try await withThrowingTaskGroup(of: (Int, [PlannedEMFMeasurement]).self) { group in
            for page in 1..<pageCount {
                group.addTask {
                    (page, try await plannedEMFPage(bbox: bbox, operatorIDs: operatorIDs, offset: page * Self.plannedEMFPageSize).data)
                }
            }
            var pages = Array(repeating: [PlannedEMFMeasurement](), count: pageCount)
            for try await (page, rows) in group { pages[page] = rows }
            return pages
        }
        return (first.data + later.joined(), total)
    }

    private func plannedEMFPage(bbox: BBox, operatorIDs: Set<Int>, offset: Int) async throws -> Page<PlannedEMFMeasurement> {
        var query: [URLQueryItem] = []
        query.add("bbox", bbox.query)
        query.add("operatorIds", list: Array(operatorIDs.sorted().prefix(Self.plannedEMFOperatorIDLimit)))
        query.add("limit", String(Self.plannedEMFPageSize))
        if offset > 0 {
            query.add("offset", String(offset))
        } else {
            query.add("includeTotal", "true")
        }
        // A 404 means every EMF country is hidden from this account
        do {
            return try await api.page(Endpoint(.get, "/emf/measurements", query: query, wait: .failFast), as: PlannedEMFMeasurement.self)
        } catch APIError.http(status: 404, code: _, message: _) {
            return Page(data: [], paging: nil)
        }
    }
}
