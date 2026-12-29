import CoreLocation

struct ObservedSiteRecord: Decodable, Sendable {
    struct PlacementRecord: Decodable, Sendable {
        struct Point: Decodable, Sendable {
            let latitude: Double
            let longitude: Double
        }

        let kind: String
        let radiusMeters: Int?
        let confidence: Double?
        let probability: Double?
        let stationId: Int?
        let observedSiteId: Int?
        let address: String?
        let city: String?
        let fit: Point?
    }

    struct Evidence: Decodable, Sendable {
        let people: Int
        let squares: Int?
        let distinctDays: Int?
        let timingAdvanceShare: Double?
    }

    let id: Int
    let node: String
    let enbid: Int?
    let gnbid: Int?
    let lac: Int?
    let rnc: Int?
    let cid: Int?
    let stationId: Int?
    let operatorId: Int?
    let guestOperatorIds: [Int]?
    let plmns: [String]?
    let countryCode: String?
    let regionId: Int?
    let latitude: Double?
    let longitude: Double?
    let placement: PlacementRecord?
    let evidence: Evidence?
    let status: EstimatedSite.Status
    let matchedStationId: Int?
    let suggestedStationId: Int?
    let replacedByObservedSiteIds: [Int]?
    let isPublic: Bool
    let notPublicReasons: [EstimatedSite.NotPublicReason]?
    let firstSeenOn: String?
    let lastSeenOn: String?
    let cells: [EstimatedSite.Cell]?

    func site(isMine: Bool) -> EstimatedSite? {
        guard let latitude, let longitude, let node = parsedNode else { return nil }
        return EstimatedSite(
            id: id,
            node: node,
            operatorId: operatorId,
            guestOperatorIds: guestOperatorIds ?? [],
            countryCode: countryCode,
            latitude: latitude,
            longitude: longitude,
            placement: placement?.placement(at: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)),
            people: evidence?.people,
            status: status,
            matchedStationId: matchedStationId,
            suggestedStationId: suggestedStationId,
            isPublic: isPublic,
            isMine: isMine,
            firstSeenOn: firstSeenOn,
            lastSeenOn: lastSeenOn,
            cells: cells ?? [],
            regionId: regionId,
            plmns: plmns ?? [],
            evidence: evidence.map { .init(places: $0.squares, days: $0.distinctDays, timingAdvanceShare: $0.timingAdvanceShare) },
            notPublicReasons: Set(notPublicReasons ?? [])
        )
    }

    private var parsedNode: EstimatedSite.Node? {
        switch node {
        case "enb": enbid.map { .enb($0) }
        case "gnb": gnbid.map { .gnb($0) }
        case "gsmCell": lac.flatMap { lac in cid.map { .gsmCell(lac: lac, cid: $0) } }
        case "umtsCell": rnc.flatMap { rnc in cid.map { .umtsCell(rnc: rnc, cid: $0) } }
        case "station": stationId.map { .station($0) }
        default: nil
        }
    }
}

private extension ObservedSiteRecord.PlacementRecord {
    func placement(at site: CLLocationCoordinate2D) -> EstimatedSite.Placement? {
        switch kind {
        case "fit": radiusMeters.flatMap { radius in confidence.map { .fit(radiusMeters: radius, confidence: $0) } }
        case "station": stationId.map { .atStation(stationID: $0, address: address, city: city, spotMeters: spotMeters(from: site)) }
        default: snap.flatMap { snap in probability.map { .snap(snap, probability: $0) } }
        }
    }

    private var snap: EstimatedSite.Snap? {
        switch kind {
        case "location": .location(address: address, city: city)
        case "officialSite": .registerSite(address: address, city: city)
        case "observedSite": observedSiteId.map { .estimatedSite($0) }
        default: nil
        }
    }

    private func spotMeters(from site: CLLocationCoordinate2D) -> Double? {
        guard let fit else { return nil }
        return Geodesy.distance(site, CLLocationCoordinate2D(latitude: fit.latitude, longitude: fit.longitude))
    }
}
