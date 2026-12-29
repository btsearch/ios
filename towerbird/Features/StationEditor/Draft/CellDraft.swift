import Foundation

struct CellDraft: Identifiable, Hashable, Codable {
    let id: String
    let cellID: Int?
    let rat: Rat
    var mode: NRMode?
    var bandID: Int?
    var cellType: CellType
    var sectorRef: SectorRef?
    var values: [CellField: String]
    var isFlagOn: Bool
    var notes: String
    var extraPlmns: [String]

    init(cell: Cell, features: Country.Features?, ownerPlmn: String?) {
        let schema = CellSchema(rat: cell.rat, mode: cell.mode, features: features)
        id = DraftKey.storedCell(cell.id)
        cellID = cell.id
        rat = cell.rat
        mode = schema.mode
        bandID = cell.bandId
        cellType = cell.cellType ?? .macro
        sectorRef = cell.sectorId.map { SectorRef.existing(id: $0) }
        var values: [CellField: String] = [:]
        for field in schema.fields {
            if let value = cell.value(for: field) { values[field] = String(value) }
        }
        self.values = values
        isFlagOn = cell.rat.flag.flatMap { cell.value(of: $0) } ?? false
        notes = cell.notes ?? ""
        extraPlmns = cell.extraPlmns(besides: ownerPlmn)
    }

    init(id: String = DraftKey.newCell(), rat: Rat, mode: NRMode?, sectorRef: SectorRef? = nil, bandID: Int? = nil, cellType: CellType = .macro, values: [CellField: String] = [:], isFlagOn: Bool = false, notes: String = "", extraPlmns: [String] = []) {
        self.id = id
        cellID = nil
        self.rat = rat
        self.mode = CellSchema(rat: rat, mode: mode).mode
        self.bandID = bandID
        self.cellType = cellType
        self.sectorRef = sectorRef
        self.values = values
        self.isFlagOn = isFlagOn
        self.notes = notes
        self.extraPlmns = extraPlmns
    }

    static func new(_ rat: Rat, conventions: EditConventions, id: String = DraftKey.newCell(), sectorRef: SectorRef? = nil, bandID: Int? = nil, values: [CellField: String] = [:], extraPlmns: [String] = []) -> CellDraft {
        var values = values
        if CellSchema.standalone(rat).fields.contains(.gnbidLength), values[.gnbidLength] == nil {
            values[.gnbidLength] = String(conventions.gnbidLength)
        }
        return CellDraft(id: id, rat: rat, mode: CellSchema.newCell(rat).mode, sectorRef: sectorRef, bandID: bandID, values: values, extraPlmns: extraPlmns)
    }

    func schema(_ features: Country.Features?) -> CellSchema {
        CellSchema(rat: rat, mode: mode, features: features)
    }

    func number(_ field: CellField) -> Int? {
        Int(values[field] ?? "")
    }

    var requiredFields: Set<CellField> {
        schema(nil).requiredFields(value: number)
    }

    var sentFlag: Bool { isFlagOn && schema(nil).toggledFlag != nil }
}
