import Foundation

struct MeasuredCellsQuery: Hashable, Sendable {
    private enum Owner: String {
        case stations = "matchedStationIds"
        case sites = "observedSiteIds"
    }

    private let owner: Owner
    private let ids: [Int]

    static func stations(_ ids: some Sequence<Int>) -> MeasuredCellsQuery {
        MeasuredCellsQuery(owner: .stations, ids: Set(ids).sorted())
    }

    static func sites(_ ids: some Sequence<Int>) -> MeasuredCellsQuery {
        MeasuredCellsQuery(owner: .sites, ids: Set(ids).sorted())
    }

    fileprivate func batches(of size: Int) -> [URLQueryItem] {
        stride(from: 0, to: ids.count, by: size).map { start in
            URLQueryItem(name: owner.rawValue, value: ids[start..<min(start + size, ids.count)].map(String.init).joined(separator: ","))
        }
    }
}

extension TowerbirdService {
    private static let observedOwnersLimit = 100
    private static let observedPageLimit = 200
    private static let observedCap = 4000

    // The server answers guests, but refuses a session without the observation scope
    func measuredCells(_ wanted: MeasuredCellsQuery, usesSession: Bool) async throws -> [MeasuredCell] {
        let include = URLQueryItem(name: "include", value: "footprint,edges")
        let cells: [MeasuredCell] = try await observed("/observed/cells", of: wanted, adding: [include], usesSession: usesSession)
        return cells.filter { Rat.known.contains($0.rat) }.uniqued(by: \.id)
    }

    func carrierSets(_ wanted: MeasuredCellsQuery, usesSession: Bool) async throws -> [CarrierSet] {
        try await observed("/observed/carrier-sets", of: wanted, usesSession: usesSession)
    }

    private func observed<T: Decodable & Sendable>(_ path: String, of wanted: MeasuredCellsQuery, adding extra: [URLQueryItem] = [], usesSession: Bool) async throws -> [T] {
        var items: [T] = []
        for owners in wanted.batches(of: Self.observedOwnersLimit) {
            let query = [owners] + extra + [URLQueryItem(name: "limit", value: String(Self.observedPageLimit))]
            items += try await allPages(path, query: query, auth: usesSession ? .optional : .guest, cap: Self.observedCap)
        }
        return items
    }
}
