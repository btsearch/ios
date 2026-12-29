import Foundation

extension StationDraft {
    func payload() -> SubmissionChange {
        let edits = isRemoval ? SubmissionChange.Edits() : changes()
        return SubmissionChange(action: form.action, stationId: station?.id, edits: edits, note: form.reviewerNote.nonBlankValue)
    }

    func changes() -> SubmissionChange.Edits {
        var edits = SubmissionChange.Edits()
        let stationFields = stationChanges()
        if !stationFields.isEmpty { edits.station = stationFields }
        edits.location = locationFields()

        var sectorChanges = form.deletedSectorIDs.sorted().map { SubmissionChange.SectorChange.delete(id: $0) }
        for sector in form.sectors {
            if let id = sector.sectorID {
                if sector.apiAzimuth != sector.originalAzimuth { sectorChanges.append(.update(id: id, azimuth: sector.apiAzimuth)) }
            } else {
                sectorChanges.append(.create(key: sector.id, azimuth: sector.apiAzimuth))
            }
        }
        if !sectorChanges.isEmpty { edits.sectors = sectorChanges }

        var cellChanges = form.removedCells.compactMap(\.cellID).sorted().map { SubmissionChange.CellChange(action: .delete, id: $0) }
        for cell in form.cells {
            if cell.cellID == nil {
                cellChanges.append(createChange(for: cell))
            } else if let change = updateChange(for: cell) {
                cellChanges.append(change)
            }
        }
        if !cellChanges.isEmpty { edits.cells = cellChanges }
        return edits
    }

    func changeCount(of edits: SubmissionChange.Edits) -> Int {
        let fields = edits.station
        let stationCount = [fields?.operatorId != nil, fields?.hostStationId != nil, fields?.siteId != nil, fields?.notes != nil, fields?.backhaul != nil].count(where: { $0 }) + (fields?.identifiers?.count ?? 0)
        return stationCount + locationChangeCount(edits.location) + (edits.sectors?.count ?? 0) + (edits.cells?.count ?? 0) + photos.changeCount
    }

    func standsWithoutUploads(_ edits: SubmissionChange.Edits) -> Bool {
        if isRemoval { return true }
        if isNewStation { return !needsPhotos }
        return edits != SubmissionChange.Edits() || photos.picks.allowed(for: form.action)?.isEmpty == false
    }

    // The server takes a new station without cells only with a photo
    var needsPhotos: Bool { isNewStation && form.cells.isEmpty }

    private func stationChanges() -> SubmissionChange.StationFields {
        var fields = SubmissionChange.StationFields()
        if let operatorID = form.operatorID, operatorID != station?.operatorId { fields.operatorId = operatorID }
        fields.siteId = Self.textChange(form.siteID, from: station?.siteId)
        fields.notes = Self.textChange(form.notes, from: station?.notes)
        let identifiers = changedIdentifierKinds.map { kind in
            SubmissionChange.StationFields.Identifier(kind: kind, value: form.identifiers[kind]?.nonBlankValue)
        }
        if !identifiers.isEmpty { fields.identifiers = identifiers }
        let backhaul = form.backhaul
        if let medium = backhaul.medium {
            let speed = Int(backhaul.speed)
            let isMicrowave = medium == .microwave
            let model = isMicrowave ? backhaul.model.nonBlankValue : nil
            let originalModel = isMicrowave ? station?.backhaul?.model?.nonBlankValue : nil
            if medium.rawValue != station?.backhaul?.medium || speed != station?.backhaul?.speedMbps || model != originalModel {
                fields.backhaul = .set(SubmissionChange.StationFields.Backhaul(medium: medium.rawValue, speedMbps: speed, model: model))
            }
        } else if station?.backhaul?.medium.flatMap(BackhaulMedium.init(rawValue:)) != nil {
            fields.backhaul = .cleared
        }
        if conventions.allowsHostStations, hostInPlace != station?.hostStationId {
            fields.hostStationId = ProposedValue(hostInPlace)
        }
        return fields
    }

    var changedIdentifierKinds: [StationIdentifierKind] {
        StationIdentifierKind.allCases.filter { kind in
            form.identifiers[kind]?.nonBlankValue != station?.identifier(kind)?.nonBlankValue
        }
    }

    private func createChange(for cell: CellDraft) -> SubmissionChange.CellChange {
        let schema = schema(of: cell)
        var change = SubmissionChange.CellChange(action: .create, rat: cell.rat, bandId: cell.bandID, cellType: cell.cellType)
        change.mode = schema.mode
        for field in schema.fields {
            if let value = cell.number(field) { change.values[field] = ProposedValue.set(value) }
        }
        for field in schema.unknownTogetherFields where change.values[field] == nil { change.values[field] = .cleared }
        change.sector = cell.sectorRef.map { ProposedValue<SectorRef>.set($0) }
        change.notes = cell.notes.nonBlankValue.map { ProposedValue<String>.set($0) }
        if let flag = cell.rat.flag { change.flags[flag] = cell.sentFlag }
        if !cell.extraPlmns.isEmpty { change.plmns = CellNetworks.sent(extra: cell.extraPlmns, ownerPlmn: conventions.primaryPlmn) }
        return change
    }

    func updateChange(for cell: CellDraft) -> SubmissionChange.CellChange? {
        guard let id = cell.cellID, let original = original(of: cell) else { return nil }
        let schema = schema(of: cell)
        var change = SubmissionChange.CellChange(action: .update, id: id)
        for field in schema.fields {
            let value = cell.number(field)
            if value != original.value(for: field) { change.values[field] = ProposedValue(value) }
        }
        if cell.bandID != original.bandId, let band = cell.bandID { change.bandId = band }
        if schema.mode != original.schema.mode { change.mode = schema.mode }
        if cell.cellType != (original.cellType ?? .macro) { change.cellType = cell.cellType }
        if cell.sectorRef != original.sectorId.map({ SectorRef.existing(id: $0) }) {
            change.sector = ProposedValue(cell.sectorRef)
        }
        if let flag = cell.rat.flag, cell.sentFlag != (original.value(of: flag) ?? false) { change.flags[flag] = cell.sentFlag }
        change.notes = Self.textChange(cell.notes, from: original.notes)
        if isNetworksChanged(cell) { change.plmns = CellNetworks.sent(extra: cell.extraPlmns, ownerPlmn: conventions.primaryPlmn) }
        guard change.hasFields else { return nil }
        if schema.isNonStandalone {
            // The server fills in stored values and refuses them on an NSA cell, even a gNBID of 0 that it returns as null
            for field in CellSchema.nonStandaloneRefuses where change.mode != nil || original.value(for: field) != nil { change.values[field] = .cleared }
        }
        return change
    }

    static func textChange(_ value: String, from original: String?) -> ProposedValue<String>? {
        let proposed = value.nonBlankValue
        guard proposed != original?.nonBlankValue else { return nil }
        return ProposedValue(proposed)
    }
}
