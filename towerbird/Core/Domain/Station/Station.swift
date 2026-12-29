import Foundation

protocol StationIdentifiable {
    var id: Int { get }
    var siteId: String? { get }
    var nodeName: String? { get }
}

extension StationIdentifiable {
    var displayID: String { siteId ?? nodeName ?? "#\(id)" }
}

struct Station: Decodable, Identifiable, Sendable, StationIdentifiable {
    let id: Int
    let siteId: String?
    let nodeName: String?
    let operatorId: Int?
    var locationId: Int?
    let hostStationId: Int?
    let status: StationStatus
    let isConfirmed: Bool
    let notes: String?
    let identifiers: [StationIdentifier]?
    let createdAt: Date?
    let updatedAt: Date?
    let statusChangedAt: Date?
    let guestOperatorIds: [Int]?
    let operatorInfo: Operator?
    var location: Location?
    let cells: [Cell]?
    let sectors: [Sector]?
    let backhaul: Backhaul?
    let match: SearchMatch?
    let sightings: Sightings?

    enum CodingKeys: String, CodingKey {
        case id, siteId, nodeName, operatorId, locationId, hostStationId, status, isConfirmed, notes, identifiers
        case createdAt, updatedAt, statusChangedAt, guestOperatorIds, location, cells, sectors, backhaul, match, sightings
        case operatorInfo = "operator"
    }

    func identifier(_ kind: StationIdentifierKind) -> String? {
        identifiers?.first { $0.kind == kind.rawValue }?.value
    }

    var isVirtual: Bool { hostStationId != nil }
}

extension Station: RevisionedRecord {}

enum StationStatus: String, CaseIterable, Hashable, Sendable, Codable, OpenEnum {
    case active, awaitingCells, inactive, other

    static let filterable: [StationStatus] = [.active, .awaitingCells, .inactive]
}

struct StationIdentifier: Decodable, Hashable, Sendable {
    let kind: String
    let value: String
}

enum StationIdentifierKind: String, CaseIterable, Sendable, Codable, CodingKeyRepresentable {
    case networksId, networksName, operatorName
}

struct SearchMatch: Decodable, Hashable, Sendable {
    enum Field: String {
        case siteId, networksId, networksName, operatorName, cid, longCid, enbid, eci, gnbid, nci, city, address

        var identifierKind: StationIdentifierKind? { StationIdentifierKind(rawValue: rawValue) }
    }

    let field: String
    let value: String?
    let type: String?

    var knownField: Field? { Field(rawValue: field) }
    var isSimilar: Bool { type == "similar" }
}

// A nil azimuth is an omnidirectional antenna
struct Sector: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let azimuth: Int?

    static let omnidirectional = 360

    static func normalized(_ azimuth: Int?) -> Int? {
        azimuth == omnidirectional ? nil : azimuth
    }

    static func storedKey(_ id: Int) -> String {
        "sector-\(id)"
    }

    static func name(at index: Int) -> String {
        String(localized: "A\(index + 1)", comment: "Short name of a station's azimuth by its position, as in A1")
    }
}

enum SectorRef: Hashable, Sendable, Codable {
    case existing(id: Int)
    case new(key: String)
}

struct Backhaul: Decodable, Hashable, Sendable {
    let medium: String?
    let speedMbps: Int?
    let model: String?
}

enum BackhaulMedium: String, CaseIterable, Hashable, Sendable, Codable {
    case fiber, microwave, satellite, xdsl

    var title: String {
        switch self {
        case .fiber: String(localized: "Fiber")
        case .microwave: String(localized: "Microwave")
        case .satellite: String(localized: "Satellite")
        case .xdsl: "xDSL"
        }
    }

    var systemImage: String {
        switch self {
        case .fiber: "cable.connector"
        case .microwave: "dot.radiowaves.right"
        case .satellite: "antenna.radiowaves.left.and.right.circle"
        case .xdsl: "phone.connection"
        }
    }

    static func title(for raw: String?) -> String? {
        guard let raw else { return nil }
        return BackhaulMedium(rawValue: raw)?.title ?? raw.capitalized
    }
}
