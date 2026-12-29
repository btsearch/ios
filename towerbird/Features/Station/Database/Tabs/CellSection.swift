import Foundation

struct CellGroup: Identifiable {
    struct Key: Hashable {
        let rat: Rat
        let bandID: Int?
        let mode: NRMode?
        let node: Int?
        let channel: Int?
    }

    let id: Key
    let rat: Rat
    let band: Band?
    let mode: NRMode?
    let node: Int?
    let channel: Int?
    let cellType: CellType?
    let cells: [Cell]
    let azimuths: [Int: String]
    var directions: [Int: CellDirection] = [:]
    var channels: [Int] = []
    var reportedBands: [String] = []
    var isEstimated = false

    var schema: CellSchema { CellSchema(rat: rat, mode: mode) }

    var nodeLabel: String? {
        guard let node, let field = schema.nodeField else { return nil }
        return field.labelled(node)
    }

    var duplex: String? {
        band?.duplex.map { $0.uppercased() }
    }

    var hasNotes: Bool { cells.contains(where: \.hasTableNotes) }

    var hasNotesColumn: Bool { hasNotes && !isEstimated }

    fileprivate var sortKey: (Int, Int, Int, Int, Int) {
        (schema.isNonStandalone ? 1 : 0, band?.labelMhz ?? .max, node ?? .max, channel ?? 0, band?.id ?? .max)
    }
}

struct CellSection {
    let rat: Rat
    var groups: [CellGroup]

    var cells: [Cell] { groups.flatMap(\.cells) }
    var count: Int { groups.reduce(0) { $0 + $1.cells.count } }

    var sharedLine: String {
        let relevant = cells.filter { !$0.schema.isNonStandalone }
        if rat == .nr, relevant.isEmpty { return String(localized: "Non-standalone") }
        var parts: [String] = []
        func uniform(_ values: [Int?]) -> Int? {
            let set = Set(values.compactMap { $0 })
            return set.count == 1 && values.allSatisfy({ $0 != nil }) ? set.first : nil
        }
        switch rat {
        case .nr:
            if let gnb = uniform(relevant.map(\.gnbid)) { parts.append(CellField.gnbid.labelled(gnb)) }
            if let tac = uniform(relevant.map(\.tac)) { parts.append(CellField.tac.labelled(tac)) }
        case .lte:
            if let tac = uniform(relevant.map(\.tac)) { parts.append(CellField.tac.labelled(tac)) }
            let nodes = relevant.nodes(.enbid)
            if nodes.count == 1, let node = nodes.first { parts.append(CellField.enbid.labelled(node)) }
            if nodes.count > 1 { parts.append(String(localized: "\(nodes.count) eNBIDs")) }
        case .umts:
            if let rnc = uniform(relevant.map(\.rnc)) { parts.append(CellField.rnc.labelled(rnc)) }
            if let lac = uniform(relevant.map(\.lac)) { parts.append(CellField.lac.labelled(lac)) }
        case .gsm:
            if let lac = uniform(relevant.map(\.lac)) { parts.append(CellField.lac.labelled(lac)) }
        case .cdma, .iot, .other:
            break
        }
        return .gapJoined(parts)
    }

    var hasSeveralNodes: Bool {
        Set(groups.compactMap(\.node)).count > 1
    }

    @MainActor
    static func make(cells: [Cell], sectors: [Sector], catalog: Catalog) -> [CellSection] {
        let sectorAzimuths = Dictionary(sectors.map { ($0.id, $0.azimuth) }, uniquingKeysWith: { first, _ in first })
        let byRat = Dictionary(grouping: cells.filter { $0.rat != .other }, by: \.rat)
        return byRat.sorted { $0.key.sortOrder < $1.key.sortOrder }.map { rat, ratCells in
            let grouped = Dictionary(grouping: ratCells) { cell in
                CellGroup.Key(rat: rat, bandID: cell.bandId, mode: cell.mode, node: node(of: cell), channel: cell.channel)
            }
            let groups = grouped.map { key, cells in
                let first = cells[0]
                var azimuths: [Int: String] = [:]
                for cell in cells {
                    guard let sectorID = cell.sectorId, let azimuth = sectorAzimuths[sectorID] else { continue }
                    azimuths[cell.id] = Azimuth(azimuth).shortTitle
                }
                return CellGroup(
                    id: key,
                    rat: rat,
                    band: first.band ?? catalog.band(first.bandId),
                    mode: first.mode,
                    node: node(of: first),
                    channel: first.channel,
                    cellType: mostCommonType(in: cells),
                    cells: cells.sorted { $0.orderKey(azimuths: sectorAzimuths) < $1.orderKey(azimuths: sectorAzimuths) },
                    azimuths: azimuths
                )
            }
            .sorted { $0.sortKey < $1.sortKey }
            return CellSection(rat: rat, groups: groups)
        }
    }

    // The database has no channel of a 2G cell, so only measured ones name it
    @MainActor
    static func make(measured: [MeasuredCell], directions: [Int: CellDirection], catalog: Catalog) -> [CellSection] {
        let measuredByID = Dictionary(measured.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var sections = make(cells: measured.map(\.tableCell), sectors: [], catalog: catalog)
        for section in sections.indices {
            for index in sections[section].groups.indices {
                let group = sections[section].groups[index]
                let cells = group.cells.compactMap { measuredByID[$0.id] }
                sections[section].groups[index].isEstimated = true
                sections[section].groups[index].directions = directions
                sections[section].groups[index].channels = group.rat == .gsm ? Set(cells.compactMap(\.arfcn)).sorted() : []
                sections[section].groups[index].reportedBands = group.band == nil ? cells.flatMap(\.reportedBandNames).uniqued() : []
            }
        }
        return sections
    }

    private static func node(of cell: Cell) -> Int? {
        cell.schema.nodeField.flatMap { cell.value(for: $0) }
    }

    private static func mostCommonType(in cells: [Cell]) -> CellType? {
        let types = cells.compactMap(\.cellType)
        return CellType.allCases
            .filter { types.contains($0) }
            .max { lhs, rhs in types.count(where: { $0 == lhs }) < types.count(where: { $0 == rhs }) }
    }
}

private extension MeasuredCell {
    var reportedBandNames: [String] {
        (reportedBands ?? []).map { band in
            switch rat {
            case .nr: "n\(band)"
            case .lte, .umts: "B\(band)"
            default: "\(band)"
            }
        }
    }
}

extension Collection<Cell> {
    func nodes(_ field: CellField) -> Set<Int> {
        Set(compactMap { $0.schema.nodeField == field ? $0.value(for: field) : nil })
    }
}

extension CellField {
    func labelled(_ value: Int) -> String {
        "\(label) \(value)"
    }
}
