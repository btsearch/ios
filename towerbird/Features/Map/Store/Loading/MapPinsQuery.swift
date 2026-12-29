struct MapPinsQuery: Hashable {
    typealias Fetched = AreaLoader<MapPinsQuery, [MapPin]>.Fetched

    let listID: String?
    let limit: Int
    let filters: MapFilters
    let bandIDs: [String]
    let sectors: Bool

    func isServed(by loaded: MapPinsQuery) -> Bool {
        loaded.listID == listID && loaded.limit == limit && loaded.filters == filters && (loaded.sectors || !sectors)
    }

    func fetch(in box: BBox, service: TowerbirdService, lookup: PlaceLookup) async throws -> Fetched {
        switch filters.source {
        case .database:
            let page = try await service.mapLocations(bbox: box, filters: filters, bandIDs: bandIDs, includeSectors: sectors, listID: listID, limit: limit)
            return await Self.pins(of: page) { MapPin($0, lookup: lookup) }
        case .register:
            let page = try await service.registerLocations(bbox: box, filters: filters, includeSectors: sectors, listID: listID, limit: limit)
            return await Self.pins(of: page) { MapPin($0, lookup: lookup) }
        }
    }

    private static func pins<Place: Sendable>(of page: Page<Place>, pin: @escaping @Sendable (Place) -> MapPin) async -> Fetched {
        let places = page.data
        let pins = await Task.detached(priority: .userInitiated) { places.map(pin) }.value
        return Fetched(answer: pins, rows: pins.count, total: page.paging?.total)
    }
}
