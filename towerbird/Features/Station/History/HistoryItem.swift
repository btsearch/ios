import Foundation

struct HistoryItem: Decodable, Identifiable, Hashable, Sendable {
    enum Source: String, Hashable, Sendable, OpenEnum {
        case api, imported = "import", system, other
    }

    let id: Int
    let createdAt: Date
    let source: Source?
    let author: UserRef?
    let isRevert: Bool?
    let changes: [HistoryChange]
}

struct HistoryChange: Decodable, Hashable, Sendable {
    struct PhotoRef: Decodable, Hashable, Sendable {
        let id: String?
        let urls: Photo.URLs?
    }

    struct MainPhoto: Decodable, Hashable, Sendable {
        let from: PhotoRef?
        let to: PhotoRef?
    }

    enum Kind: String, Hashable, Sendable, OpenEnum {
        case station, location, identifiers, backhaul, sectors, cells, photos, other
    }

    enum Action: String, Hashable, Sendable, OpenEnum {
        case create, update, delete, other
    }

    enum RevertStatus: String, Hashable, Sendable, OpenEnum {
        case notReverted = "none", partial, complete, other
    }

    struct CellChange: Decodable, Hashable, Sendable {
        let id: Int?
        let rat: Rat?
        let bandId: Int?
        let cid: Int?
        let clid: Int?
        let mode: NRMode?
        let fields: [FieldChange]?

        func value(for field: CellField) -> Int? {
            switch field {
            case .cid: cid
            case .clid: clid
            default: nil
            }
        }
    }

    let kind: Kind
    let action: Action
    let revertStatus: RevertStatus?
    let fields: [FieldChange]?
    let cells: [CellChange]?
    let added: [PhotoRef]?
    let removed: [PhotoRef]?
    let main: MainPhoto?
}

struct FieldChange: Decodable, Hashable, Sendable {
    let field: String
    let from: JSONValue?
    let to: JSONValue?
}
