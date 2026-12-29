import Foundation

extension StationDraft {
    func restore(_ edited: DraftSnapshot, over base: DraftSnapshot, catalog: Catalog) {
        let (kept, opened) = (edited.form, base.form)
        if kept.operatorID != opened.operatorID, kept.operatorID != form.operatorID {
            let conventions = catalog.editConventions(for: subject(withOperator: kept.operatorID))
            if let id = kept.operatorID {
                setOperator(id, conventions: conventions, clearsOwner: false)
            } else {
                adoptOperator(nil, conventions: conventions)
            }
        }

        var next = form
        func take<Value: Equatable>(_ field: WritableKeyPath<StationForm, Value>) {
            if kept[keyPath: field] != opened[keyPath: field] { next[keyPath: field] = kept[keyPath: field] }
        }
        take(\.action)
        take(\.hostStationID)
        take(\.siteID)
        take(\.notes)
        take(\.backhaul.medium)
        take(\.backhaul.speed)
        take(\.backhaul.model)
        take(\.reviewerNote)
        for kind in StationIdentifierKind.allCases { take(\.identifiers[kind]) }
        for rat in Rat.allCases { take(\.areaCodes[rat]) }
        next.place = Self.merged(kept.place, over: opened.place, into: form.place)
        if next.place != form.place { regionAnsweredAt = nil }

        (next.sectors, next.deletedSectorIDs) = mergedSectors(kept, over: opened)
        let refs = Set(next.sectors.map(\.ref))
        func withoutGoneSector(_ cell: CellDraft) -> CellDraft {
            var cell = cell
            if let ref = cell.sectorRef, !refs.contains(ref) { cell.sectorRef = nil }
            return cell
        }
        let merged = mergedCells(kept, over: opened)
        next.cells = merged.cells.map(withoutGoneSector)
        next.removedCells = merged.removed.map(withoutGoneSector)
        next.removedPositions = merged.positions
        replaceForm(with: next)
        if edited.photos != base.photos { photos.restore(edited.photos) }
    }

    private static func merged(_ edited: PlaceDraft, over base: PlaceDraft, into fresh: PlaceDraft) -> PlaceDraft {
        var place = fresh
        func take<Value: Equatable>(_ field: WritableKeyPath<PlaceDraft, Value>) {
            if edited[keyPath: field] != base[keyPath: field] { place[keyPath: field] = edited[keyPath: field] }
        }
        take(\.point)
        take(\.region)
        take(\.city)
        take(\.address)
        let (kept, opened) = (edited.structure, base.structure)
        if (kept.type, kept.ownerID, kept.ownerName) != (opened.type, opened.ownerID, opened.ownerName) {
            place.structure.type = kept.type
            place.structure.ownerID = kept.ownerID
            place.structure.ownerName = kept.ownerName
        }
        take(\.structure.note)
        return place
    }

    private func mergedSectors(_ edited: StationForm, over base: StationForm) -> ([SectorDraft], Set<Int>) {
        var result = form.sectors
        var deleted = form.deletedSectorIDs
        let baseByID = Dictionary(base.sectors.map { ($0.id, $0) }) { first, _ in first }
        let editedIDs = Set(edited.sectors.map(\.id))
        for sector in base.sectors where !editedIDs.contains(sector.id) {
            result.removeAll { $0.id == sector.id }
            if let id = sector.sectorID, form.sectors.contains(where: { $0.sectorID == id }) { deleted.insert(id) }
        }
        for sector in edited.sectors {
            if let old = baseByID[sector.id] {
                if sector.azimuth != old.azimuth, let index = result.firstIndex(where: { $0.id == sector.id }) {
                    result[index].azimuth = sector.azimuth
                }
            } else if !result.contains(where: { $0.id == sector.id }) {
                if let id = sector.sectorID {
                    guard deleted.contains(id) else { continue }
                    deleted.remove(id)
                }
                result.append(sector)
            }
        }
        return (result, deleted)
    }

    private func mergedCells(_ edited: StationForm, over base: StationForm) -> (cells: [CellDraft], removed: [CellDraft], positions: [String: Int]) {
        let fresh = Dictionary((form.cells + form.removedCells).map { ($0.id, $0) }) { first, _ in first }
        let old = Dictionary((base.cells + base.removedCells).map { ($0.id, $0) }) { first, _ in first }
        var used = Set<String>()

        func merged(_ kept: CellDraft) -> CellDraft? {
            if let before = old[kept.id] {
                guard let current = fresh[kept.id] else { return kept.cellID == nil ? kept : nil }
                return applying(kept, over: before, to: current)
            }
            if kept.cellID != nil { return fresh[kept.id] }
            return kept
        }

        var result: [CellDraft] = []
        var removed: [CellDraft] = []
        for kept in edited.cells {
            guard let cell = merged(kept) else { continue }
            result.append(cell)
            used.insert(kept.id)
        }
        for kept in edited.removedCells {
            guard let cell = merged(kept), cell.cellID != nil else { continue }
            removed.append(cell)
            used.insert(kept.id)
        }
        for cell in form.cells where !used.contains(cell.id) && old[cell.id] == nil { result.append(cell) }
        for cell in form.removedCells where !used.contains(cell.id) && old[cell.id] == nil { removed.append(cell) }

        let freshOrder = Dictionary(form.cells.enumerated().map { ($1.id, $0) }) { first, _ in first }
        let positions = Dictionary(removed.map { ($0.id, form.removedPositions[$0.id] ?? freshOrder[$0.id] ?? result.count) }) { first, _ in first }
        return (result, removed, positions)
    }

    private func applying(_ kept: CellDraft, over before: CellDraft, to current: CellDraft) -> CellDraft {
        var cell = current
        func take<Value: Equatable>(_ field: WritableKeyPath<CellDraft, Value>) {
            if kept[keyPath: field] != before[keyPath: field] { cell[keyPath: field] = kept[keyPath: field] }
        }
        take(\.mode)
        take(\.bandID)
        take(\.cellType)
        take(\.sectorRef)
        take(\.isFlagOn)
        take(\.notes)
        for field in Set(kept.values.keys).union(before.values.keys) { take(\.values[field]) }
        if kept.extraPlmns != before.extraPlmns { cell.extraPlmns = CellNetworks.extra(kept.extraPlmns, besides: conventions.primaryPlmn) }
        return cell
    }
}
