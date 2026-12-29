import Foundation

struct Cell: Decodable, Identifiable, Hashable, Sendable, RadioIdentity {
    let id: Int
    let rat: Rat
    let bandId: Int?
    let sectorId: Int?
    let cellType: CellType?
    let isConfirmed: Bool?
    let notes: String?
    let plmns: [String]?
    let band: Band?
    let createdAt: Date?
    let updatedAt: Date?
    let sightings: Sightings?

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
    let supportsIot: Bool?

    let mode: NRMode?
    let gnbid: Int?
    let gnbidLength: Int?
    let nci: Int?
    let arfcn: Int?
    let supportsRedCap: Bool?

    var channel: Int? { schema.channelField.flatMap(value(for:)) }

    var channelLabel: String {
        schema.channelField?.label ?? String(localized: "Channel", comment: "Label before a cell's radio channel number")
    }
}

extension Cell {
    enum Freshness {
        case new, updated
    }

    var freshness: Freshness? {
        if createdAt?.isRecent == true { return .new }
        if updatedAt?.isRecent == true { return .updated }
        return nil
    }
}

extension Cell {
    func identifier(for field: SearchMatch.Field) -> Int? {
        switch field {
        case .cid: cid
        case .longCid: longCid
        case .enbid: enbid
        case .eci: eci
        case .gnbid: gnbid
        case .nci: nci
        case .siteId, .networksId, .networksName, .operatorName, .city, .address: nil
        }
    }
}
