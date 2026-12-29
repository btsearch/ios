import CoreLocation

struct MapSector: Hashable, Sendable {
    let azimuth: Azimuth
    let brand: OperatorBrand
}

struct MapPin: Hashable, Sendable, Positioned {
    let id: MapSelection
    let latitude: Double
    let longitude: Double
    let brands: [OperatorBrand]
    let title: String
    let heading: PlaceHeading?
    let countryCode: String?
    var sectors: [MapSector] = []
    var ring = MarkerRing.standard
    var stationIDs: [Int] = []

    var accessibilityLabel: String {
        var parts = [title] + brands.drawingOrder.map(\.displayName)
        if let status = ring.status { parts.append(status.title) }
        return .commaJoined(parts)
    }
}

extension MapPin {
    private struct Transmitter {
        let brand: OperatorBrand
        let directions: Set<Azimuth>
    }

    init(_ location: MapLocation, lookup: PlaceLookup) {
        let stations = location.stations ?? []
        let look = MarkerLook(stations: stations) { lookup.brand(forOperatorID: $0) }
        let transmitters = stations.map { Transmitter(brand: lookup.brand(forOperatorID: $0.operatorId), directions: Azimuth.directions(of: $0.sectors)) }
        let stationIDs = stations.compactMap(\.id)
        self.init(
            id: .location(location.id),
            latitude: location.latitude,
            longitude: location.longitude,
            brands: look.brands,
            title: lookup.title(of: location),
            heading: lookup.heading(of: location),
            countryCode: location.countryCode ?? lookup.countryCode(forRegionID: location.regionId),
            sectors: Self.sectors(of: transmitters),
            ring: look.ring,
            stationIDs: stationIDs.count == stations.count ? stationIDs : []
        )
    }

    init(_ location: OfficialLocation, lookup: PlaceLookup) {
        let transmitters = (location.sites ?? []).map { Transmitter(brand: lookup.brand(forOperatorID: $0.operatorId), directions: $0.directions) }
        self.init(
            id: .register(location.id),
            latitude: location.latitude,
            longitude: location.longitude,
            brands: transmitters.map(\.brand),
            title: lookup.title(of: location),
            heading: lookup.heading(of: location),
            countryCode: location.countryCode,
            sectors: Self.sectors(of: transmitters)
        )
    }

    private static func sectors(of transmitters: [Transmitter]) -> [MapSector] {
        let unique = Set(transmitters.flatMap { transmitter in transmitter.directions.map { MapSector(azimuth: $0, brand: transmitter.brand) } })
        return unique.sorted { ($0.brand.rank, $0.azimuth) < ($1.brand.rank, $1.azimuth) }
    }
}
