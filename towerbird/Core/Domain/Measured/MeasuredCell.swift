import Foundation

struct MeasuredCell: Decodable, Identifiable, Hashable, Sendable {
    struct Geometry: Decodable, Hashable, Sendable {
        struct Origin: Decodable, Hashable, Sendable, Positioned {
            let latitude: Double
            let longitude: Double
        }

        struct Level: Decodable, Hashable, Sendable {
            let fromMeters: Int
            let toMeters: Int
            let meanDbm: Double
            let meanSinrDb: Double?
        }

        let origin: Origin?
        let bearingDegrees: Double
        let spreadDegrees: Double
        let reachMeters: Int
        let reachByTimingAdvanceMeters: Int?
        let meanRsrqDb: Double?
        let meanSinrDb: Double?
        let levelByDistance: [Level]
    }

    struct Edge: Decodable, Hashable, Sendable {
        enum Kind: String, Hashable, Sendable, OpenEnum {
            case handedOver, faded, otherLayer, unmeasured, other

            static let known: [Kind] = [.handedOver, .faded, .otherLayer, .unmeasured]
        }

        let kind: Kind
        let lengthMeters: Int
        let geometry: GeoLines
    }

    let id: Int
    let rat: Rat
    let operatorId: Int?
    let bandId: Int?
    let bandwidthKhz: Int?
    let supportsEndc: Bool?
    let hasUnconfirmedValues: Bool
    let sampleCount: Int
    let personCount: Int
    let squareCount: Int
    let firstSeenOn: String
    let lastSeenOn: String
    let matchedCellId: Int?
    let matchedStationId: Int?
    let observedSiteId: Int?
    let geometry: Geometry?
    let footprint: GeoLines?
    let edges: [Edge]?
    let reportedBands: [Int]?
    let isBarred: Bool?
    let isAccessClosed: Bool?
    let isReservedForOperatorUse: Bool?

    let lac: Int?
    let cid: Int?
    let bsic: Int?

    let rnc: Int?
    let longCid: Int?
    let psc: Int?
    let uarfcn: Int?

    let tac: Int?
    let enbid: Int?
    let clid: Int?
    let eci: Int?
    let pci: Int?
    let earfcn: Int?

    let gnbid: Int?
    let nci: Int?
    let arfcn: Int?
}

extension MeasuredCell: RadioIdentity {
    var gnbidLength: Int? { nil }

    var sightings: Sightings { Sightings(firstSeenOn: firstSeenOn, lastSeenOn: lastSeenOn) }

    var number: Int? { value(for: rat.cellIDField) }

    var areaCode: Int? { rat.areaField.flatMap(value(for:)) }

    var waitsForSecondPerson: Bool {
        !hasUnconfirmedValues && personCount < 2 && physicalID == nil && areaCode == nil && bandwidthKhz == nil
    }
}

extension Sequence<MeasuredCell> {
    func busiest(ofDatabaseCell id: Int) -> MeasuredCell? {
        filter { $0.matchedCellId == id }.max { $0.sampleCount < $1.sampleCount }
    }
}
