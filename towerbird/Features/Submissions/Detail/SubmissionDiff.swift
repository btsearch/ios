import CoreLocation
import Foundation

struct SubmissionDiff {
    struct SectorRow: Identifiable {
        let id: String
        let change: FieldDiff
        let bands: [BandLabel]
    }

    struct ProposedField: Hashable {
        let label: String
        let value: String
    }

    struct CellRow: Identifiable {
        enum Kind {
            case added, removed, changed
        }

        let id: Int
        let kind: Kind
        let title: String
        let changedFields: [FieldDiff]
        let proposedFields: [ProposedField]
    }

    struct PhotoThumb: Identifiable {
        let id: String
        let thumbURL: URL?
        let displayURL: URL?
        var isMain = false
    }

    struct PhotoLine: Identifiable {
        enum Kind {
            case uploaded, pending, selected, removed, main
        }

        let kind: Kind
        let text: String
        var hint: String?
        var thumbs: [PhotoThumb] = []

        var id: Kind { kind }
    }

    struct CellGroup: Identifiable {
        let rat: Rat
        let rows: [CellRow]

        var id: Rat { rat }
        var title: String { rat == .other ? String(localized: "Cells") : rat.title }
    }

    let isCompared: Bool
    var station: [FieldDiff] = []
    var location: [FieldDiff] = []
    var moveNote: String?
    var sectors: [SectorRow] = []
    var cellGroups: [CellGroup] = []
    var photoLines: [PhotoLine] = []

    var isEmpty: Bool {
        station.isEmpty && location.isEmpty && sectors.isEmpty && cellGroups.isEmpty && photoLines.isEmpty
    }
}

extension SubmissionDiff {
    @MainActor
    init(submission: Submission, live: Station?, catalog: Catalog, units: UnitSystem, uploadedPhotos: [SubmissionPhoto]?) {
        self = Builder(submission: submission, live: live, catalog: catalog, units: units, uploadedPhotos: uploadedPhotos ?? []).build()
    }
}

@MainActor
private struct Builder {
    let submission: Submission
    let live: Station?
    let catalog: Catalog
    let units: UnitSystem
    let uploadedPhotos: [SubmissionPhoto]

    private let liveCells: [Int: Cell]
    private let liveSectors: [Int: Sector]
    private let plan: SectorPlan

    private var compares: Bool { live != nil }
    private var changes: Submission.Changes { submission.changes }

    init(submission: Submission, live: Station?, catalog: Catalog, units: UnitSystem, uploadedPhotos: [SubmissionPhoto]) {
        self.submission = submission
        self.live = live
        self.catalog = catalog
        self.units = units
        self.uploadedPhotos = uploadedPhotos
        liveCells = Dictionary((live?.cells ?? []).map { ($0.id, $0) }) { first, _ in first }
        liveSectors = Dictionary((live?.sectors ?? []).map { ($0.id, $0) }) { first, _ in first }
        plan = submission.changes.sectorPlan(live: live.map { $0.sectors ?? [] })
    }

    func build() -> SubmissionDiff {
        var diff = SubmissionDiff(isCompared: compares)
        if let part = changes.station { diff.station = stationFields(part) }
        if let part = changes.location { (diff.location, diff.moveNote) = locationFields(part) }
        diff.sectors = sectorRows()
        diff.cellGroups = cellGroups()
        diff.photoLines = photoLines()
        return diff
    }

    private static var none: String { String(localized: "None") }

    private static func text(_ value: String?) -> String? {
        value?.nonBlankOriginal
    }

    private static func flag(_ value: Bool) -> String {
        value ? String(localized: "Yes") : String(localized: "No")
    }

    private func diffed(_ label: String, _ old: String?, _ new: String?, into fields: inout [FieldDiff]) {
        guard compares else {
            fields.append(FieldDiff(label: label, proposal: new ?? Self.none))
            return
        }
        if old != new { fields.append(FieldDiff(label: label, from: old, to: new)) }
    }

    private func operatorName(_ id: Int) -> String {
        FieldText.operatorName(id, catalog: catalog)
    }

    private func regionName(_ id: Int) -> String {
        FieldText.regionName(id, catalog: catalog)
    }

    private func bandName(_ id: Int?) -> String {
        FieldText.band(id, catalog: catalog)
    }

    private func networks(_ plmns: [String]) -> String {
        FieldText.networks(plmns, catalog: catalog) ?? Self.none
    }

    private func proposedExtraPlmns(_ entry: Submission.CellEntry) -> [String]? {
        let owner = catalog.operatorInfo(changes.station?.operatorId ?? live?.operatorId ?? submission.operatorId)
        return entry.extraPlmns.map { CellNetworks.extra($0, besides: owner?.primaryPlmn) }
    }

    private func stationFields(_ part: Submission.StationPart) -> [FieldDiff] {
        var fields: [FieldDiff] = []
        if let siteId = part.siteId {
            diffed(FieldText.label(for: "siteId"), Self.text(live?.siteId), Self.text(siteId.value), into: &fields)
        }
        if let operatorID = part.operatorId {
            diffed(FieldText.label(for: "operatorId"), live?.operatorId.map(operatorName), operatorName(operatorID), into: &fields)
        }
        if let host = part.hostStationId {
            diffed(FieldText.label(for: "hostStationId"), live?.hostStationId.map(FieldText.numbered), host.value.map(FieldText.numbered), into: &fields)
        }
        let identifiers = part.identifiers ?? []
        let operatorShortName = catalog.operatorInfo(submission.operatorId)?.shortLabel
        for kind in [StationIdentifierKind.operatorName, .networksId, .networksName] {
            guard let entry = identifiers.first(where: { $0.kind == kind.rawValue }) else { continue }
            diffed(kind.label(operator: operatorShortName), Self.text(live?.identifier(kind)), Self.text(entry.value), into: &fields)
        }
        let liveBackhaul = live?.backhaul
        switch part.backhaul {
        case nil:
            break
        case .cleared?:
            diffed(FieldText.label(for: "medium"), BackhaulMedium.title(for: liveBackhaul?.medium), nil, into: &fields)
        case let .set(backhaul)?:
            if let medium = backhaul.medium {
                diffed(FieldText.label(for: "medium"), BackhaulMedium.title(for: liveBackhaul?.medium), BackhaulMedium.title(for: medium.value), into: &fields)
            }
            if let speed = backhaul.speedMbps {
                diffed(FieldText.label(for: "speedMbps"), liveBackhaul?.speedMbps.map(String.init), speed.value.map(String.init), into: &fields)
            }
            if let model = backhaul.model {
                diffed(FieldText.label(for: "model"), Self.text(liveBackhaul?.model), Self.text(model.value), into: &fields)
            }
        }
        if let notes = part.notes {
            diffed(FieldText.label(for: "notes"), Self.text(live?.notes), Self.text(notes.value), into: &fields)
        }
        return fields
    }

    private func locationFields(_ part: Submission.LocationPart) -> (fields: [FieldDiff], moveNote: String?) {
        var fields: [FieldDiff] = []
        var moveNote: String?
        let location = live?.location
        if let point = part.point {
            diffed(String(localized: "Coordinates"), location.map { Formatting.coordinate($0.coordinate) }, Formatting.coordinate(point), into: &fields)
            if let from = location?.coordinate {
                let distance = Geodesy.distance(from, point)
                if distance >= 1 {
                    let shown = Formatting.distance(distance, units: units)
                    moveNote = part.move == .location
                        ? String(localized: "The whole location moves by \(shown).")
                        : String(localized: "The station moves by \(shown).")
                }
            }
        }
        if let regionID = part.regionId {
            diffed(FieldText.label(for: "regionId"), location?.regionId.map(regionName), regionName(regionID), into: &fields)
        }
        if let city = part.city {
            diffed(FieldText.label(for: "city"), Self.text(location?.city), Self.text(city.value), into: &fields)
        }
        if let address = part.address {
            diffed(FieldText.label(for: "address"), Self.text(location?.address), Self.text(address.value), into: &fields)
        }
        guard let structure = part.structure else { return (fields, moveNote) }
        let liveStructure = location?.structure
        if let type = structure.type {
            diffed(FieldText.label(for: "structureType"), liveStructure?.type?.title, type.value.map(FieldText.structureType), into: &fields)
        }
        if let name = structure.ownerName {
            diffed(FieldText.label(for: "structureOwner"), liveStructure?.owner?.name, StructureOwner.proposedTitle(name), into: &fields)
        } else if let owner = structure.ownerId {
            diffed(FieldText.label(for: "structureOwner"), liveStructure?.owner?.name, owner.value.map(ownerName), into: &fields)
        }
        if let note = structure.note {
            diffed(FieldText.label(for: "structureNote"), Self.text(liveStructure?.note), Self.text(note.value), into: &fields)
        }
        return (fields, moveNote)
    }

    private func ownerName(_ id: Int) -> String {
        if let owner = catalog.structureOwner(id) { return owner.name }
        if let owner = live?.location?.structure?.owner, owner.id == id { return owner.name }
        return FieldText.numbered(id)
    }

    private func sectorRows() -> [SubmissionDiff.SectorRow] {
        plan.sectors.compactMap { sector -> SubmissionDiff.SectorRow? in
            let change: FieldDiff
            switch sector.kind {
            case .added:
                change = sectorChange(String(localized: "New azimuth"), from: nil, to: Azimuth(sector.azimuth).title)
            case .changed:
                if compares, let live = sector.live, Sector.normalized(live.azimuth) == Sector.normalized(sector.azimuth) { return nil }
                change = sectorChange(String(localized: "Azimuth"), from: sector.live.map { Azimuth($0.azimuth).title }, to: Azimuth(sector.azimuth).title)
            case .removed:
                change = sectorChange(String(localized: "Removed azimuth"), from: Azimuth(sector.azimuth).title, to: nil)
            case .listed:
                change = sectorChange(String(localized: "Azimuth"), from: nil, to: Azimuth(sector.azimuth).title)
            }
            return SubmissionDiff.SectorRow(id: sector.id, change: change, bands: bands(sectorID: sector.sectorID, key: sector.kind == .removed ? nil : sector.key))
        }
    }

    private func sectorChange(_ label: String, from: String?, to: String?) -> FieldDiff {
        if !compares, from == nil, let to { return FieldDiff(label: label, proposal: to) }
        return FieldDiff(label: label, from: from, to: to)
    }

    private func bands(sectorID: Int?, key: String?) -> [BandLabel] {
        var cells: [(rat: Rat, band: Band?)] = []
        if let sectorID {
            for cell in live?.cells ?? [] where cell.sectorId == sectorID {
                cells.append((cell.rat, cell.band ?? catalog.band(cell.bandId)))
            }
        }
        for entry in changes.cells where entry.action != .delete {
            let onSector = (sectorID != nil && entry.sectorId == sectorID) || (key != nil && entry.sectorKey == key)
            let liveCell = entry.id.flatMap { liveCells[$0] }
            guard onSector, let rat = entry.rat ?? liveCell?.rat, rat != .other else { continue }
            cells.append((rat, catalog.band(entry.bandId ?? liveCell?.bandId)))
        }
        return BandLabel.distinct(in: cells)
    }

    private func cellGroups() -> [SubmissionDiff.CellGroup] {
        var rowsByRat: [Rat: [(key: CellOrderKey, row: SubmissionDiff.CellRow)]] = [:]
        for entry in changes.cells {
            let liveCell = entry.id.flatMap { liveCells[$0] }
            let rat = entry.rat ?? liveCell?.rat ?? .other
            let row: SubmissionDiff.CellRow
            switch entry.action {
            case .delete:
                let removed: [FieldDiff] = liveCell.map { cell in
                    CellSchema(rat: rat, mode: cell.mode).carriedFields.compactMap { field in
                        cell.value(for: field).map { FieldDiff(label: field.label, from: String($0), to: nil) }
                    }
                } ?? []
                let title = liveCell.map { cell in cellTitle(CellSchema(rat: rat, mode: cell.mode), bandID: cell.bandId, value: cell.value(for:)) }
                    ?? entry.id.map { String(localized: "Cell #\($0)") } ?? String(localized: "Cell")
                row = SubmissionDiff.CellRow(id: entry.changeId, kind: .removed, title: title, changedFields: removed, proposedFields: [])
            case .create:
                row = SubmissionDiff.CellRow(id: entry.changeId, kind: .added, title: proposedTitle(entry, rat: rat, liveCell: nil), changedFields: [], proposedFields: proposedFields(entry, rat: rat, liveCell: nil))
            case .update:
                let title = proposedTitle(entry, rat: rat, liveCell: liveCell)
                if compares, let liveCell {
                    let fields = changedFields(entry, rat: rat, liveCell: liveCell)
                    guard !fields.isEmpty else { continue }
                    row = SubmissionDiff.CellRow(id: entry.changeId, kind: .changed, title: title, changedFields: fields, proposedFields: [])
                } else {
                    row = SubmissionDiff.CellRow(id: entry.changeId, kind: .changed, title: title, changedFields: [], proposedFields: proposedFields(entry, rat: rat, liveCell: liveCell))
                }
            case .other:
                continue
            }
            rowsByRat[rat, default: []].append((key: orderKey(entry, rat: rat, liveCell: liveCell), row: row))
        }
        return rowsByRat
            .sorted { $0.key.sortOrder < $1.key.sortOrder }
            .map { rat, rows in SubmissionDiff.CellGroup(rat: rat, rows: rows.sorted { lhs, rhs in lhs.key < rhs.key }.map(\.row)) }
    }

    private func orderKey(_ entry: Submission.CellEntry, rat: Rat, liveCell: Cell?) -> CellOrderKey {
        CellOrderKey(
            rat: rat,
            mode: entry.mode ?? liveCell?.mode,
            mhz: catalog.band(entry.bandId ?? liveCell?.bandId)?.labelMhz,
            azimuth: azimuthAfter(entry, liveCell: liveCell),
            value: { field in
                switch entry.values[field] {
                case let .set(value)?: return value
                case .cleared?: return nil
                case nil: return liveCell?.value(for: field)
                }
            },
            tiebreak: entry.changeId
        )
    }

    private func azimuthAfter(_ entry: Submission.CellEntry, liveCell: Cell?) -> Int? {
        switch plan.target(of: entry) {
        case nil: liveCell?.sectorId.flatMap { liveSectors[$0]?.azimuth }
        case .cleared?: nil
        case let .proposed(sector)?: sector.azimuth
        case let .station(sectorID)?: liveSectors[sectorID]?.azimuth
        }
    }

    private func cellTitle(_ schema: CellSchema, bandID: Int?, value: (CellField) -> Int?) -> String {
        let field = schema.cellIDField
        return .gapJoined(bandName(bandID), value(field).map { "\(field.label) \($0)" })
    }

    private func proposedTitle(_ entry: Submission.CellEntry, rat: Rat, liveCell: Cell?) -> String {
        cellTitle(CellSchema(rat: rat, mode: entry.mode ?? liveCell?.mode), bandID: entry.bandId ?? liveCell?.bandId) { field in
            entry.values[field]?.value ?? liveCell?.value(for: field)
        }
    }

    private func proposedAzimuth(_ entry: Submission.CellEntry) -> String? {
        switch plan.target(of: entry) {
        case nil: nil
        case .cleared?: Self.none
        case let .proposed(sector)?: Azimuth(sector.azimuth).title
        case let .station(sectorID)?: liveSectors[sectorID].map { Azimuth($0.azimuth).title }
        }
    }

    private func proposedFields(_ entry: Submission.CellEntry, rat: Rat, liveCell: Cell?) -> [SubmissionDiff.ProposedField] {
        var fields: [SubmissionDiff.ProposedField] = []
        func add(_ label: String, _ value: String?) {
            if let value { fields.append(SubmissionDiff.ProposedField(label: label, value: value)) }
        }
        add(FieldText.label(for: "sector"), proposedAzimuth(entry))
        let mode = entry.mode ?? liveCell?.mode
        if rat == .nr, let mode, mode != .other { add(FieldText.label(for: "mode"), mode.title) }
        for field in CellSchema(rat: rat, mode: mode).carriedFields {
            add(field.label, entry.values[field]?.value.map(String.init))
        }
        if let flag = rat.flag, let value = entry.flags[flag] { add(flag.label, Self.flag(value)) }
        if let extras = proposedExtraPlmns(entry), !extras.isEmpty { add(FieldText.label(for: "extraPlmns"), networks(extras)) }
        add(FieldText.label(for: "cellType"), entry.cellType.map(\.title))
        add(FieldText.label(for: "notes"), Self.text(entry.notes))
        return fields
    }

    private func changedFields(_ entry: Submission.CellEntry, rat: Rat, liveCell: Cell) -> [FieldDiff] {
        var fields: [FieldDiff] = []
        func compare(_ label: String, _ old: String?, _ new: String?) {
            if old != new { fields.append(FieldDiff(label: label, from: old, to: new)) }
        }
        let oldBand = bandName(liveCell.bandId)
        compare(FieldText.label(for: "bandId"), oldBand, entry.bandId.map { bandName($0) } ?? oldBand)
        if let proposed = proposedAzimuth(entry) {
            let oldAzimuth = liveCell.sectorId.map { id in liveSectors[id].map { Azimuth($0.azimuth).title } ?? "#\(id)" } ?? Self.none
            compare(FieldText.label(for: "sector"), oldAzimuth, proposed)
        }
        if rat == .nr, let mode = entry.mode { compare(FieldText.label(for: "mode"), liveCell.mode?.title, mode.title) }
        for field in CellSchema(rat: rat, mode: entry.mode ?? liveCell.mode).carriedFields {
            guard let proposed = entry.values[field] else { continue }
            compare(field.label, liveCell.value(for: field).map(String.init), proposed.value.map(String.init))
        }
        if let flag = rat.flag, let value = entry.flags[flag] {
            compare(flag.label, Self.flag(liveCell.value(of: flag) ?? false), Self.flag(value))
        }
        if let extras = proposedExtraPlmns(entry) {
            let owner = catalog.operatorInfo(live?.operatorId ?? submission.operatorId)
            compare(FieldText.label(for: "extraPlmns"), networks(liveCell.extraPlmns(besides: owner?.primaryPlmn)), networks(extras))
        }
        compare(FieldText.label(for: "cellType"), liveCell.cellType?.title, entry.cellType?.title)
        compare(FieldText.label(for: "notes"), Self.text(liveCell.notes), Self.text(entry.notes))
        return fields
    }

    private static let uploadGracePeriod: TimeInterval = 3600

    private var isRecent: Bool {
        Date.now.timeIntervalSince(submission.createdAt) < Self.uploadGracePeriod
    }

    private func photoLines() -> [SubmissionDiff.PhotoLine] {
        guard let photos = changes.photos else { return [] }
        let uploaded = uploadedPhotos.map { SubmissionDiff.PhotoThumb(id: $0.id, thumbURL: $0.thumbURL, displayURL: $0.displayURL, isMain: $0.isMain) }
        let selected = photos.selected.map { SubmissionDiff.PhotoThumb(id: $0.id, thumbURL: $0.thumbURL, displayURL: $0.displayURL, isMain: $0.isMain == true) }
        let removed = photos.removed.map { SubmissionDiff.PhotoThumb(id: $0.id, thumbURL: $0.thumbURL, displayURL: $0.displayURL) }
        let arrived = max(photos.uploadedCount, uploaded.count)
        let announced = isRecent ? max(photos.announcedCount, arrived) : arrived
        var lines: [SubmissionDiff.PhotoLine] = []
        if announced > 0 { lines.append(.init(kind: .uploaded, text: String(localized: "\(announced) new photos"), thumbs: uploaded)) }
        if announced > arrived {
            lines.append(.init(kind: .pending, text: String(localized: "\(announced - arrived) photos may still be uploading"), hint: String(localized: "They should show up here in a few seconds or minutes")))
        }
        if !selected.isEmpty { lines.append(.init(kind: .selected, text: String(localized: "The station will show \(selected.count) more photos"), thumbs: selected)) }
        if !removed.isEmpty { lines.append(.init(kind: .removed, text: String(localized: "The station will stop showing \(removed.count) photos"), thumbs: removed)) }
        if let main = (uploaded + selected).first(where: \.isMain) {
            lines.append(.init(kind: .main, text: String(localized: "New main photo"), thumbs: [main]))
        }
        return lines
    }
}
