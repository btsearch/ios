import Foundation

enum CellField: String, CaseIterable, Hashable, Sendable, Codable, CodingKeyRepresentable {
    case lac, cid, bsic, rnc, psc, uarfcn, tac, enbid, clid, pci, earfcn, gnbid, gnbidLength, arfcn

    static let maxDigits = 10
}

enum CellFlag: String, CaseIterable, Hashable, Sendable {
    case supportsIot, supportsRedCap
}

private struct Technology {
    var fields: [CellField] = []
    var limits: [CellField: Int] = [:]
    var areaField: CellField?
    var nodeFields: [CellField] = []
    var cellIDField: CellField = .cid
    var physicalIDField: CellField = .pci
    var pciNodeField: CellField?
    var channelField: CellField?
    var required: Set<CellField> = []
    var flag: CellFlag?
    var maxExtraPlmns = 0
    var nodeAndCellUnknownTogether = false
    // The server refuses a cell ID repeated within its node only for these
    var refusesRepeatedIdentity = false
    var defaultMode: NRMode?

    static func of(_ rat: Rat) -> Technology {
        switch rat {
        case .gsm: gsm
        case .umts: umts
        case .lte: lte
        case .nr: nr
        case .cdma, .iot, .other: Technology()
        }
    }

    private static let maxShort = 65_535

    private static let gsm = Technology(
        fields: [.lac, .cid, .bsic],
        limits: [.lac: maxShort, .cid: maxShort, .bsic: 63],
        areaField: .lac,
        physicalIDField: .bsic,
        required: [.lac, .cid],
        refusesRepeatedIdentity: true
    )

    private static let umts = Technology(
        fields: [.rnc, .cid, .lac, .psc, .uarfcn],
        limits: [.rnc: maxShort, .cid: maxShort, .lac: maxShort, .psc: 511, .uarfcn: 16_383],
        areaField: .lac,
        nodeFields: [.rnc],
        physicalIDField: .psc,
        channelField: .uarfcn,
        maxExtraPlmns: 5,
        nodeAndCellUnknownTogether: true,
        refusesRepeatedIdentity: true
    )

    private static let lte = Technology(
        fields: [.tac, .enbid, .clid, .pci, .earfcn],
        limits: [.tac: maxShort, .enbid: 1_048_575, .clid: CellIdentity.maxLteClid, .pci: 503, .earfcn: 262_143],
        areaField: .tac,
        nodeFields: [.enbid],
        cellIDField: .clid,
        pciNodeField: .enbid,
        channelField: .earfcn,
        required: [.tac],
        flag: .supportsIot,
        maxExtraPlmns: 5,
        nodeAndCellUnknownTogether: true,
        refusesRepeatedIdentity: true
    )

    private static let nr = Technology(
        fields: [.tac, .gnbid, .gnbidLength, .clid, .pci, .arfcn],
        limits: [.tac: 16_777_215, .gnbid: 4_294_967_295, .clid: 16_383, .pci: 1_007, .arfcn: 3_279_165],
        areaField: .tac,
        nodeFields: [.gnbid, .gnbidLength],
        cellIDField: .clid,
        channelField: .arfcn,
        required: [.tac],
        flag: .supportsRedCap,
        maxExtraPlmns: 11,
        defaultMode: .nsa
    )

    // NSA cells hang off the LTE anchor, so they carry only their radio values
    static let nonStandalone = Technology(fields: [.pci, .arfcn], limits: nr.limits, cellIDField: .pci, channelField: .arfcn)
}

extension Rat {
    var areaField: CellField? { Technology.of(self).areaField }

    var cellIDField: CellField { Technology.of(self).cellIDField }

    var physicalIDField: CellField { Technology.of(self).physicalIDField }

    var maxExtraPlmns: Int { Technology.of(self).maxExtraPlmns }

    var flag: CellFlag? { Technology.of(self).flag }
}

// A missing NR mode is SA, as the server stores it
struct CellSchema: Hashable, Sendable {
    let rat: Rat
    let mode: NRMode?
    var features: Country.Features?

    init(rat: Rat, mode: NRMode?, features: Country.Features? = nil) {
        self.rat = rat
        self.mode = rat == .nr ? (mode == .nsa ? .nsa : .sa) : nil
        self.features = features
    }

    static func standalone(_ rat: Rat) -> CellSchema {
        CellSchema(rat: rat, mode: nil)
    }

    static func newCell(_ rat: Rat) -> CellSchema {
        CellSchema(rat: rat, mode: Technology.of(rat).defaultMode)
    }

    var isNonStandalone: Bool { mode == .nsa }

    private var technology: Technology { isNonStandalone ? .nonStandalone : .of(rat) }

    var carriesAreaCode: Bool { technology.areaField != nil }

    var fields: [CellField] {
        technology.fields.filter(isCollected)
    }

    private func isCollected(_ field: CellField) -> Bool {
        switch field {
        case .psc: features?.psc == true
        case .bsic: features?.bsic == true
        default: true
        }
    }

    func maxValue(of field: CellField) -> Int? {
        technology.limits[field]
    }

    var channelField: CellField? { technology.channelField }

    var cellIDField: CellField { technology.cellIDField }

    var nodeField: CellField? { technology.nodeFields.first }

    var nodeFields: [CellField] { technology.nodeFields }

    var identityFields: Set<CellField> {
        Set([cellIDField, .pci]).intersection(technology.fields)
    }

    var carriesPci: Bool { technology.fields.contains(.pci) }

    var pciNodeField: CellField? { technology.pciNodeField }

    // What a new station without an ID is named after, and what the cell ID is unique within
    var siteField: CellField? { nodeField ?? technology.areaField }

    var refusesRepeatedIdentity: Bool { technology.refusesRepeatedIdentity }

    var requiredFields: Set<CellField> { technology.required }

    func requiredFields(value: (CellField) -> Int?) -> Set<CellField> {
        var required = technology.required
        if technology.nodeAndCellUnknownTogether, let node = nodeField, (value(node) ?? 0) != 0 { required.insert(cellIDField) }
        return required
    }

    func mayLeaveCellIDUnknown(of cell: Cell) -> Bool {
        guard technology.nodeAndCellUnknownTogether, let node = nodeField else { return false }
        return cell.value(for: cellIDField) == nil && cell.value(for: node) != nil
    }

    // The server only takes these as unknown together, so unknown ones are sent as null
    var unknownTogetherFields: [CellField] {
        guard technology.nodeAndCellUnknownTogether, let node = nodeField else { return [] }
        return [node, cellIDField]
    }

    // The server refuses these on an NSA cell, even when it filled them in itself
    static let nonStandaloneRefuses: [CellField] = {
        let kept = Set(Technology.nonStandalone.fields).union([.gnbidLength])
        return Technology.of(.nr).fields.filter { !kept.contains($0) }
    }()

    // The server stores a gNBID length even on NSA cells, which have no gNBID
    var ignoredFields: Set<CellField> {
        isNonStandalone ? [.gnbidLength] : []
    }

    var carriedFields: [CellField] {
        Technology.of(rat).fields.filter { !ignoredFields.contains($0) }
    }

    var toggledFlag: CellFlag? {
        isNonStandalone ? nil : rat.flag
    }
}

enum CellIdentity {
    static let gnbidLengths = 22...32
    static let maxLteClid = 255
    private static let nciBits = 36

    static func eci(enbid: Int, clid: Int) -> Int {
        enbid * 256 + clid
    }

    static func nci(gnbid: Int, clid: Int, gnbidLength: Int) -> Int {
        (gnbid << (nciBits - gnbidLength)) + clid
    }

    static func fits(gnbid: Int, length: Int) -> Bool {
        gnbid < 1 << length
    }

    static func fits(clid: Int, gnbidLength: Int) -> Bool {
        clid < 1 << (nciBits - gnbidLength)
    }
}

extension Cell {
    var schema: CellSchema { CellSchema(rat: rat, mode: mode) }

    func value(of flag: CellFlag) -> Bool? {
        switch flag {
        case .supportsIot: supportsIot
        case .supportsRedCap: supportsRedCap
        }
    }
}
