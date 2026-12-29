import Foundation

extension StationDraft {
    func sectorName(ref: SectorRef?) -> String? {
        form.sectors.firstIndex { $0.ref == ref }.map(Sector.name(at:))
    }

    func cellCount(of ref: SectorRef) -> Int {
        form.cells.count(where: { $0.sectorRef == ref })
    }

    func isEdited(_ cell: CellDraft) -> Bool {
        updateChange(for: cell) != nil
    }

    func isNetworksChanged(_ cell: CellDraft) -> Bool {
        guard let original = original(of: cell) else { return false }
        return Set(cell.extraPlmns) != Set(original.extraPlmns(besides: livePlmn))
    }

    func sharedAreaField(of cell: CellDraft) -> CellField? {
        guard schema(of: cell).carriesAreaCode, form.sharedAreaValue(for: cell.rat) != nil else { return nil }
        return cell.rat.areaField
    }

    func summary(of cell: CellDraft) -> String {
        var hidden: Set<CellField> = [.gnbidLength]
        if form.sharedAreaValue(for: cell.rat) != nil, let field = cell.rat.areaField { hidden.insert(field) }
        let shown = schema(of: cell).fields.filter { !hidden.contains($0) }.compactMap { field in
            cell.values[field].flatMap { $0.isEmpty ? nil : "\(field.label) \($0)" }
        }
        return .gapJoined(Array(shown.prefix(3)))
    }

    func gnbidLength(of cell: CellDraft) -> Int {
        cell.number(.gnbidLength) ?? conventions.gnbidLength
    }

    func derivedIdentity(of cell: CellDraft) -> (label: String, value: Int)? {
        guard let clid = cell.number(.clid) else { return nil }
        switch cell.rat {
        case .lte:
            guard let enbid = cell.number(.enbid) else { return nil }
            return (FieldText.label(for: "eci"), CellIdentity.eci(enbid: enbid, clid: clid))
        case .nr where !schema(of: cell).isNonStandalone:
            guard let gnbid = cell.number(.gnbid) else { return nil }
            let length = gnbidLength(of: cell)
            guard CellIdentity.gnbidLengths.contains(length) else { return nil }
            return (FieldText.label(for: "nci"), CellIdentity.nci(gnbid: gnbid, clid: clid, gnbidLength: length))
        default:
            return nil
        }
    }
}
