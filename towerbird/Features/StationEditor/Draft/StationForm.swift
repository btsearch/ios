import Foundation

struct StationForm: Codable, Equatable {
    var action: Submission.Action
    var operatorID: Int?
    var hostStationID: Int?
    var siteID = ""
    var identifiers: [StationIdentifierKind: String] = [:]
    var notes = ""
    var place: PlaceDraft
    var backhaul = BackhaulDraft()
    var sectors: [SectorDraft] = []
    var deletedSectorIDs: Set<Int> = []
    var cells: [CellDraft] = []
    var removedCells: [CellDraft] = []
    var removedPositions: [String: Int] = [:]
    var areaCodes: [Rat: AreaCode] = [:]
    var reviewerNote = ""
}

struct DraftSnapshot: Codable, Equatable {
    var form: StationForm
    var photos: PhotoForm
}

struct BackhaulDraft: Codable, Equatable {
    var medium: BackhaulMedium?
    var speed = ""
    var model = ""
}

enum AreaCode: Hashable, Codable {
    case shared(String)
    case perCell
}

struct SectorDraft: Identifiable, Hashable, Codable {
    let id: String
    let sectorID: Int?
    var azimuth: String
    let originalAzimuth: Int?

    var ref: SectorRef { sectorID.map { SectorRef.existing(id: $0) } ?? .new(key: id) }
    var degrees: Int? { Int(azimuth) }
    var direction: Azimuth? { degrees.flatMap(Azimuth.init(entered:)) }
    var apiAzimuth: Int? { Sector.normalized(degrees) }
    var title: String { degrees.map { Azimuth($0).shortTitle } ?? String(localized: "No azimuth") }
}

struct DraftIssue: Equatable {
    let message: String?
    var isToDo = false
}
