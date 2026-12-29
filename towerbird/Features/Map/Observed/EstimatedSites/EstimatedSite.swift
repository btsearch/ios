import Foundation

struct EstimatedSite: Identifiable, Hashable, Sendable, Positioned {
    enum Node: Hashable, Sendable {
        case enb(Int)
        case gnb(Int)
        case gsmCell(lac: Int, cid: Int)
        case umtsCell(rnc: Int, cid: Int)
        case station(Int)

        var rat: Rat? {
            switch self {
            case .enb: .lte
            case .gnb: .nr
            case .gsmCell: .gsm
            case .umtsCell: .umts
            case .station: nil
            }
        }
    }

    enum Status: String, Sendable, OpenEnum {
        case matched, suggested, unmatched, ignored, replaced, other
    }

    enum NotPublicReason: String, Hashable, Sendable, OpenEnum {
        case replaced, ignored, notEstimated, unconfirmed, looseFit, possibleSmallCell, privateCountry, other
    }

    struct Evidence: Hashable, Sendable {
        let places: Int?
        let days: Int?
        let timingAdvanceShare: Double?
    }

    enum Snap: Hashable, Sendable {
        case location(address: String?, city: String?)
        case registerSite(address: String?, city: String?)
        case estimatedSite(Int)
    }

    enum Placement: Hashable, Sendable {
        case fit(radiusMeters: Int, confidence: Double)
        case snap(Snap, probability: Double)
        case atStation(stationID: Int, address: String?, city: String?, spotMeters: Double? = nil)
    }

    struct Cell: Decodable, Hashable, Sendable {
        let id: Int
        let rat: Rat
        let bandId: Int?
        let clid: Int?
        let cid: Int?
    }

    let id: Int
    let node: Node
    let operatorId: Int?
    let guestOperatorIds: [Int]
    let countryCode: String?
    let latitude: Double
    let longitude: Double
    let placement: Placement?
    let people: Int?
    let status: Status
    let matchedStationId: Int?
    let suggestedStationId: Int?
    let isPublic: Bool
    var isMine: Bool
    let firstSeenOn: String?
    let lastSeenOn: String?
    let cells: [Cell]
    var regionId: Int? = nil
    var plmns: [String] = []
    var evidence: Evidence? = nil
    var notPublicReasons: Set<NotPublicReason> = []

    var hasTooFewReadings: Bool {
        guard case .fit = placement else { return false }
        return evidence?.timingAdvanceShare == 0 && notPublicReasons.contains(.looseFit)
    }

    var radiusMeters: Int? {
        guard case let .fit(radius, _) = placement, !hasTooFewReadings else { return nil }
        return radius
    }

    var waitsForConfirmation: Bool {
        !isPublic && notPublicReasons.allSatisfy { $0 == .unconfirmed }
    }

    var operatorIDs: [Int] { [operatorId].compactMap { $0 } + guestOperatorIds }

    var title: String {
        switch node {
        case let .enb(enbid): "4G \(enbid)"
        case let .gnb(gnbid): "5G \(gnbid)"
        case let .umtsCell(rnc, cid): "3G \(rnc):\(cid)"
        case let .gsmCell(lac, cid): "2G \(lac):\(cid)"
        case .station: "#\(id)"
        }
    }

    var selection: MapSelection { .estimatedSite(id) }

    static func merged(mine: [EstimatedSite], everyone: [EstimatedSite]) -> [EstimatedSite] {
        (mine + everyone).uniqued(by: \.id)
    }
}

extension Collection<EstimatedSite> {
    func forEveryone() -> [EstimatedSite] {
        filter(\.isPublic).map { site in
            var site = site
            site.isMine = false
            return site
        }
    }
}
