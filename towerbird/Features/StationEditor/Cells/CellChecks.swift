import Foundation

extension StationDraft {
    static let maxCellChanges = 200

    private struct IdentityKey: Equatable {
        let rat: Rat
        let node: Int
        let cellID: Int
    }

    private struct PciKey: Equatable {
        let bandID: Int
        let node: Int
        let pci: Int
        let channel: Int?
    }

    var cellChangeCount: Int {
        form.removedCells.count + form.cells.count(where: { $0.cellID == nil || isEdited($0) })
    }

    // The server checks new and changed cells whole, and leaves the others alone
    func editorIssue(of cell: CellDraft, rules: CellRules) -> String? {
        guard cell.cellID == nil || isEdited(cell) else { return nil }
        return ownIssue(cell, rules: rules) ?? repeatIssue(cell)
    }

    func writtenCellIssue(rules: CellRules) -> String? {
        for cell in form.cells {
            if let issue = editorIssue(of: cell, rules: rules) { return issue }
        }
        guard cellChangeCount <= Self.maxCellChanges else {
            return String(localized: "At most \(String(Self.maxCellChanges)) cell changes per submission.")
        }
        return nil
    }

    private func ownIssue(_ cell: CellDraft, rules: CellRules) -> String? {
        let schema = schema(of: cell)
        if cell.cellID == nil || isNetworksChanged(cell) {
            let max = rules.maxNetworks(cell.rat)
            if max == 0, cell.rat.maxExtraPlmns > 0, !cell.extraPlmns.isEmpty {
                return String(localized: "\(cell.rat.name): this country takes no networks besides the owner's.")
            }
            if cell.extraPlmns.count > max {
                return String(localized: "\(cell.rat.name): at most \(max) networks besides the owner's.")
            }
            if let known = rules.knownNetworkCodes, let unknown = cell.extraPlmns.first(where: { !known.contains($0) }) {
                return String(localized: "Network \(unknown) isn't in the station's country.")
            }
        }
        for field in schema.fields {
            guard let value = cell.number(field), let max = schema.maxValue(of: field), value > max else { continue }
            return String(localized: "\(field.label): value from 0 to \(String(max)).")
        }
        guard let bandID = cell.bandID else { return nil }
        if let plan = rules.planBandIDs, !plan.contains(bandID) {
            return String(localized: "Band: not in this country's band plan.")
        }
        guard let field = schema.channelField, let channel = cell.number(field),
              let band = rules.band(bandID), band.labelMhz != nil, !BandChannels.holds(channel, band: band) else { return nil }
        return String(localized: "\(field.label): the channel doesn't fit the band.")
    }

    private func repeatIssue(_ cell: CellDraft) -> String? {
        if let key = identityKey(cell), form.cells.contains(where: { $0.id != cell.id && identityKey($0) == key }) {
            return String(localized: "\(identityLabel(of: cell.rat)) appears more than once on this station.")
        }
        guard let key = pciKey(cell),
              form.cells.contains(where: { $0.id != cell.id && pciKey($0) == key && !canSharePci(cell, $0) }) else { return nil }
        return String(localized: "PCI \(String(key.pci)) appears more than once on this band.")
    }

    private func identityKey(_ cell: CellDraft) -> IdentityKey? {
        let schema = schema(of: cell)
        guard schema.refusesRepeatedIdentity, let site = schema.siteField, let id = cell.number(schema.cellIDField) else { return nil }
        let node = cell.number(site) ?? 0
        if schema.nodeField != nil, node == 0, id == 0 { return nil }
        return IdentityKey(rat: cell.rat, node: node, cellID: id)
    }

    private func identityLabel(of rat: Rat) -> String {
        let schema = CellSchema.standalone(rat)
        let cellLabel = schema.cellIDField.label
        guard let site = schema.siteField, !(site == rat.areaField && form.sharedAreaValue(for: rat) != nil) else { return cellLabel }
        return "\(site.label) + \(cellLabel)"
    }

    private func pciKey(_ cell: CellDraft) -> PciKey? {
        let schema = schema(of: cell)
        guard schema.carriesPci, let bandID = cell.bandID, let pci = cell.number(.pci) else { return nil }
        let node = schema.pciNodeField.flatMap(cell.number) ?? 0
        return PciKey(bandID: bandID, node: node, pci: pci, channel: schema.channelField.flatMap(cell.number))
    }

    // An SA and an NSA cell may share a PCI on one sector, or where a sector is unknown
    private func canSharePci(_ cell: CellDraft, _ other: CellDraft) -> Bool {
        guard schema(of: cell).isNonStandalone != schema(of: other).isNonStandalone else { return false }
        return cell.sectorRef == nil || other.sectorRef == nil || cell.sectorRef == other.sectorRef
    }
}
