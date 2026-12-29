import CoreLocation

struct LinkedStation: Hashable, Sendable {
    let stationID: Int
    let isMatched: Bool
}

struct EstimatedStation: Identifiable, Hashable, Sendable {
    let operatorID: Int?
    let sites: [EstimatedSite]
    let named: EstimatedSite

    init(operatorID: Int?, sites: [EstimatedSite]) {
        self.operatorID = operatorID
        self.sites = sites
        named = sites.min { $0.nameRank < $1.nameRank } ?? sites[0]
    }

    var id: Int { named.id }
    var title: String { named.title }
    var siteIDs: Set<Int> { Set(sites.map(\.id)) }
    var guestOperatorIDs: [Int] { sites.flatMap(\.guestOperatorIds).uniqued().filter { $0 != operatorID } }
    var cells: [EstimatedSite.Cell] { sites.flatMap(\.cells) }
    var people: Int? { sites.compactMap(\.people).max() }
    var lastSeenOn: String? { sites.compactMap(\.lastSeenOn).max() }
    var isMine: Bool { sites.contains(where: \.isMine) }

    var sightings: Sightings? {
        guard let first = sites.compactMap(\.firstSeenOn).min(), let last = lastSeenOn else { return nil }
        return Sightings(firstSeenOn: first, lastSeenOn: last)
    }

    var linked: LinkedStation? {
        let linked = sites.compactMap(\.linked)
        return linked.first(where: \.isMatched) ?? linked.first
    }
}

struct EstimatedPoint: Hashable, Sendable {
    let stations: [EstimatedStation]

    var sites: [EstimatedSite] { stations.flatMap(\.sites) }
    var coordinate: CLLocationCoordinate2D { stations[0].named.coordinate }
    var id: Int { sites.map(\.id).min() ?? stations[0].id }

    // The others at the point may only have snapped to it
    var lead: EstimatedStation {
        stations.first { $0.named.radiusMeters != nil } ?? stations[0]
    }

    var title: String {
        stations.count == 1 ? stations[0].title : String(localized: "Estimated stations")
    }

    func station(ofSite id: Int) -> EstimatedStation? {
        stations.first { $0.siteIDs.contains(id) }
    }
}

extension Collection<EstimatedSite> {
    func estimatedPoints() -> [EstimatedPoint] {
        sorted { $0.id < $1.id }
            .groupedInOrder { [$0.latitude, $0.longitude] }
            .map { place in
                EstimatedPoint(stations: place.elements.groupedInOrder(by: \.operatorId).map { EstimatedStation(operatorID: $0.key, sites: $0.elements) })
            }
    }

    func point(ofSite id: Int) -> EstimatedPoint? {
        guard let site = first(where: { $0.id == id }) else { return nil }
        return filter { $0.coordinate.isSame(as: site.coordinate) }.estimatedPoints().first
    }
}

private extension EstimatedSite {
    var nameRank: (kind: Int, area: Int, number: Int, id: Int) {
        switch node {
        case let .enb(enbid): (0, 0, enbid, id)
        case let .gnb(gnbid): (1, 0, gnbid, id)
        case let .umtsCell(rnc, cid): (2, rnc, cid, id)
        case let .gsmCell(lac, cid): (3, lac, cid, id)
        case .station: (4, 0, 0, id)
        }
    }

    var linked: LinkedStation? {
        switch status {
        case .matched: matchedStationId.map { LinkedStation(stationID: $0, isMatched: true) }
        case .suggested: suggestedStationId.map { LinkedStation(stationID: $0, isMatched: false) }
        default: nil
        }
    }
}
