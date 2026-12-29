import Foundation

struct SubmissionEditing {
    let id: String
    let action: Submission.Action
    let storedEdits: SubmissionChange.Edits
    let storedNote: String?
}

extension StationDraft {
    static func reopening(_ submission: Submission, live: Station?, catalog: Catalog, regionAnswer: RegionAnswer = .unknown, owners: [StructureOwner]? = nil) -> (draft: StationDraft, editing: SubmissionEditing) {
        let subject = EditSubject(reopening: submission, live: live, catalog: catalog)
        let draft: StationDraft
        if let live {
            draft = StationDraft(station: live, catalog: catalog)
            if subject.changesOperator { draft.adoptOperator(subject.operatorID, conventions: catalog.editConventions(for: subject)) }
        } else {
            draft = StationDraft(newStationWith: catalog.editConventions(for: subject), operatorID: subject.operatorID)
        }
        draft.setAction(submission.action)
        draft.setReviewerNote(submission.note ?? "")
        if submission.action != .delete { draft.applyProposal(submission.changes, catalog: catalog, regionAnswer: regionAnswer) }
        if let owners { draft.adoptListedOwner(owners) }
        let photos = submission.changes.photos
        draft.photos.reopen(submissionID: submission.id, picks: photos?.picks ?? SubmissionPhotoPicks(), expectedUploads: photos?.uploadedCount ?? 0)
        draft.markOpened()
        let editing = SubmissionEditing(id: submission.id, action: submission.action, storedEdits: draft.changes(), storedNote: draft.reviewerNote.nonBlankValue)
        return (draft, editing)
    }

    func submissionPatch(_ editing: SubmissionEditing) -> SubmissionPatch {
        let note = Self.textChange(form.reviewerNote, from: editing.storedNote)
        guard editing.action != .delete else { return SubmissionPatch(edits: .init(), replaced: [], note: note) }
        var edits = changes()
        let replaced = SubmissionPatch.replacedParts(edits, comparedWith: editing.storedEdits)
        // The server keeps a stored structure that's left out, so undoing it sends the live one
        if replaced.contains(.location), edits.location?.structure == nil, editing.storedEdits.location?.structure != nil {
            let live = station?.location?.structure
            var location = edits.location ?? SubmissionChange.LocationFields()
            location.structure = SubmissionChange.LocationFields.Structure(type: live?.type?.rawValue, ownerId: live?.owner?.id, note: live?.note)
            edits.location = location
        }
        return SubmissionPatch(edits: edits, replaced: replaced, note: note, photos: photos.changedPicks(for: editing.action))
    }

    private func applyProposal(_ changes: Submission.Changes, catalog: Catalog, regionAnswer: RegionAnswer) {
        if let station = changes.station { applyStation(station) }
        if let location = changes.location { applyLocation(location, catalog: catalog, regionAnswer: regionAnswer) }
        let plan = changes.sectorPlan(live: station?.sectors ?? [])
        applySectors(plan)
        applyCells(changes.cells, plan: plan)
    }

    private func applyStation(_ part: Submission.StationPart) {
        if let siteId = part.siteId { setSiteID(siteId.value ?? "") }
        if let proposed = part.notes { setNotes(proposed.value ?? "") }
        if let host = part.hostStationId { setHostStation(host.value) }
        for identifier in part.identifiers ?? [] {
            guard let kind = StationIdentifierKind(rawValue: identifier.kind) else { continue }
            setIdentifier(identifier.value ?? "", for: kind)
        }
        switch part.backhaul {
        case nil:
            break
        case .cleared?:
            setBackhaulMedium(nil)
            setBackhaulSpeed("")
            setBackhaulModel("")
        case let .set(backhaul)?:
            if let medium = backhaul.medium?.value.flatMap(BackhaulMedium.init(rawValue:)) { setBackhaulMedium(medium) }
            if let speed = backhaul.speedMbps { setBackhaulSpeed(speed.value.map(String.init) ?? "") }
            if let model = backhaul.model { setBackhaulModel(model.value ?? "") }
        }
    }

    private func applyLocation(_ part: Submission.LocationPart, catalog: Catalog, regionAnswer: RegionAnswer) {
        if let point = part.point { setPoint(point) }
        if let move = part.move { setMove(move) }
        if let regionID = part.regionId { adoptProposedRegion(regionID, countryCode: catalog.countryCode(forRegionID: regionID), answer: regionAnswer) }
        if let city = part.city { setCity(city.value ?? "") }
        if let address = part.address { setAddress(address.value ?? "") }
        guard let structure = part.structure else { return }
        if let type = structure.type { setStructureType(type.value.map(StructureType.init(rawValue:))) }
        if let name = structure.ownerName {
            proposeOwner(name)
        } else if let owner = structure.ownerId {
            setOwner(owner.value)
        }
        if let note = structure.note { setStructureNote(note.value ?? "") }
    }

    private func applySectors(_ plan: SectorPlan) {
        for proposed in plan.sectors {
            let current = proposed.sectorID.flatMap { id in form.sectors.first { $0.sectorID == id } }
            switch proposed.kind {
            case .added:
                // Cells sent without their sectors still refer to the stored key
                addSector(degrees: proposed.azimuth ?? Sector.omnidirectional, key: proposed.key)
            case .changed:
                if let current { setAzimuth(String(proposed.azimuth ?? Sector.omnidirectional), forSectorID: current.id) }
            case .removed:
                if let current { removeSector(current) }
            case .listed:
                break
            }
        }
    }

    private func applyCells(_ entries: [Submission.CellEntry], plan: SectorPlan) {
        var cells = form.cells
        var removed: [CellDraft] = []
        for (number, entry) in entries.enumerated() {
            let index = entry.id.flatMap { id in cells.firstIndex { $0.cellID == id } }
            switch entry.action {
            case .delete:
                guard let index else { continue }
                removed.append(cells.remove(at: index))
            case .update:
                guard let index else { continue }
                cells[index] = updated(cells[index], by: entry, plan: plan)
            case .create:
                guard let rat = entry.rat, Rat.known.contains(rat) else { continue }
                cells.append(updated(CellDraft(id: DraftKey.proposedCell(number), rat: rat, mode: nil), by: entry, plan: plan))
            case .other:
                break
            }
        }
        replaceCells(cells, removing: removed)
    }

    // An update has every value, so notes it leaves out are cleared
    private func updated(_ cell: CellDraft, by entry: Submission.CellEntry, plan: SectorPlan) -> CellDraft {
        var cell = cell
        if let mode = Self.known(entry.mode) { cell.mode = CellSchema(rat: cell.rat, mode: mode).mode }
        cell.values = Self.values(of: entry, over: cell.values, fields: schema(of: cell).fields)
        if let bandID = entry.bandId { cell.bandID = bandID }
        if let cellType = Self.known(entry.cellType) { cell.cellType = cellType }
        cell.sectorRef = Self.sectorRef(of: entry, current: cell.sectorRef, plan: plan)
        if let flag = cell.rat.flag, let isOn = entry.flags[flag] { cell.isFlagOn = isOn }
        cell.notes = entry.notes ?? ""
        if let extras = entry.extraPlmns { cell.extraPlmns = CellNetworks.extra(extras, besides: conventions.primaryPlmn) }
        return cell
    }

    private static func values(of entry: Submission.CellEntry, over current: [CellField: String], fields: [CellField]) -> [CellField: String] {
        var values: [CellField: String] = [:]
        for field in fields {
            switch entry.values[field] {
            case let .set(value)?: values[field] = String(value)
            case .cleared?: break
            case nil: values[field] = current[field]
            }
        }
        return values
    }

    private static func sectorRef(of entry: Submission.CellEntry, current: SectorRef?, plan: SectorPlan) -> SectorRef? {
        switch plan.target(of: entry) {
        case nil: current
        case .cleared?: nil
        case let .proposed(sector)?: sector.ref
        case let .station(sectorID)?: .existing(id: sectorID)
        }
    }

    private static func known(_ mode: NRMode?) -> NRMode? {
        mode == .other ? nil : mode
    }

    private static func known(_ cellType: CellType?) -> CellType? {
        cellType == .other ? nil : cellType
    }
}
