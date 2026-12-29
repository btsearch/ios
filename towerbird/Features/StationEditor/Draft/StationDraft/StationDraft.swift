import CoreLocation
import Foundation
import Observation

@MainActor
@Observable
@dynamicMemberLookup
final class StationDraft {
    let station: Station?
    private(set) var form: StationForm {
        didSet {
            if form.place.region.atPoint != oldValue.place.region.atPoint, !form.place.region.isPicked {
                opened.form.place.region = form.place.region
            }
        }
    }
    private(set) var conventions: EditConventions
    let photos: PhotoDraft
    private(set) var opened: DraftSnapshot
    private(set) var neighbours: LoadState<[Station]>?
    private(set) var livePlmn: String?
    private(set) var regionLookupAttempt = 0
    private var regionFailedAt: String?
    @ObservationIgnored var regionAnsweredAt: String?

    @ObservationIgnored private let storedCells: [Int: Cell]
    @ObservationIgnored private var newSectorCounter = 0
    @ObservationIgnored private var setAsideIdentifiers: [StationIdentifierKind: String] = [:]
    @ObservationIgnored private var setAsideHost: Int?
    @ObservationIgnored private var setAsideNetworks: [String: [String]] = [:]
    @ObservationIgnored private var duplicateSources: [String: String] = [:]

    static let maxSectors = 15
    static let reviewerNoteMaxLength = 2000
    static let maxBackhaulSpeed = Int(Int32.max)
    static let networksIDMaxDigits = 9
    static let identifierMaxLength = 50
    static let siteIDMaxLength = 16
    private static let backhaulSpeedMaxDigits = String(maxBackhaulSpeed).count
    private static let backhaulModelMaxLength = 100
    private static let siteIDForbiddenPrefix: Character = "~"

    init(station: Station, conventions: EditConventions) {
        let azimuths = Dictionary((station.sectors ?? []).map { ($0.id, $0.azimuth) }, uniquingKeysWith: { first, _ in first })
        var form = StationForm(action: .update, operatorID: station.operatorId, hostStationID: station.hostStationId, place: PlaceDraft(station.location))
        form.siteID = station.siteId ?? ""
        form.identifiers = Dictionary(uniqueKeysWithValues: StationIdentifierKind.allCases.map { ($0, station.identifier($0) ?? "") })
        form.notes = station.notes ?? ""
        form.backhaul = BackhaulDraft(
            medium: station.backhaul?.medium.flatMap(BackhaulMedium.init(rawValue:)),
            speed: station.backhaul?.speedMbps.map(String.init) ?? "",
            model: station.backhaul?.model ?? ""
        )
        form.sectors = (station.sectors ?? []).map { SectorDraft(id: Sector.storedKey($0.id), sectorID: $0.id, azimuth: String($0.azimuth ?? Sector.omnidirectional), originalAzimuth: $0.azimuth) }
        form.cells = (station.cells ?? [])
            .sorted { $0.orderKey(azimuths: azimuths) < $1.orderKey(azimuths: azimuths) }
            .map { CellDraft(cell: $0, features: conventions.features, ownerPlmn: conventions.primaryPlmn) }
        form.rederiveAreaCodes(conventions)
        self.station = station
        self.form = form
        self.conventions = conventions
        livePlmn = conventions.primaryPlmn
        storedCells = Dictionary((station.cells ?? []).map { ($0.id, $0) }) { first, _ in first }
        photos = PhotoDraft(stationID: station.id, locationID: station.location?.id)
        opened = DraftSnapshot(form: form, photos: photos.form)
    }

    convenience init(station: Station, catalog: Catalog) {
        self.init(station: station, conventions: catalog.editConventions(for: EditSubject(station: station)))
    }

    init(newStationWith conventions: EditConventions, operatorID: Int?) {
        var form = StationForm(action: .create, operatorID: operatorID, place: PlaceDraft(nil))
        form.identifiers = Dictionary(uniqueKeysWithValues: StationIdentifierKind.allCases.map { ($0, "") })
        form.rederiveAreaCodes(conventions)
        station = nil
        self.form = form
        self.conventions = conventions
        storedCells = [:]
        photos = PhotoDraft(stationID: nil, locationID: nil)
        opened = DraftSnapshot(form: form, photos: photos.form)
    }

    convenience init(newStationFrom site: OfficialSite, cells: [CellDraft], conventions: EditConventions) {
        self.init(newStationWith: conventions, operatorID: site.operatorId)
        form.siteID = site.siteId?.nonBlankValue ?? ""
        if let location = site.location { form.place = PlaceDraft(register: location) }
        addCells(cells)
        markOpened()
    }

    subscript<Value>(dynamicMember keyPath: KeyPath<StationForm, Value>) -> Value {
        form[keyPath: keyPath]
    }

    var isNewStation: Bool { station == nil }

    var isRemoval: Bool { form.action == .delete }

    var subject: EditSubject {
        subject(withOperator: form.operatorID)
    }

    func subject(withOperator id: Int?) -> EditSubject {
        EditSubject(station: station, operatorID: id, regionCountry: proposedRegionCountry)
    }

    private var proposedRegionCountry: String? {
        let region = form.place.region
        guard station == nil || region.id != originalPlace.region.id else { return nil }
        return region.countryCode
    }

    var snapshot: DraftSnapshot {
        DraftSnapshot(form: form, photos: photos.form)
    }

    var isTouched: Bool { snapshot != opened }

    func markOpened() {
        opened = snapshot
    }

    func replaceForm(with restored: StationForm) {
        form = restored
    }

    func schema(of cell: CellDraft) -> CellSchema {
        cell.schema(conventions.features)
    }

    func original(of cell: CellDraft) -> Cell? {
        cell.cellID.flatMap { storedCells[$0] }
    }

    func setAction(_ action: Submission.Action) {
        form.action = action
    }

    func setOperator(_ id: Int, conventions newConventions: EditConventions, clearsOwner: Bool) {
        guard id != form.operatorID else { return }
        let returns = station?.operatorId == id
        let leaving = form.operatorID
        if returns, let station {
            for kind in StationIdentifierKind.allCases {
                if let value = setAsideIdentifiers[kind], form.identifiers[kind]?.isEmpty != false {
                    form.identifiers[kind] = value
                } else if !newConventions.identifierKinds.contains(kind) {
                    form.identifiers[kind] = station.identifier(kind) ?? ""
                }
            }
            setAsideIdentifiers = [:]
        } else {
            for kind in StationIdentifierKind.allCases where !newConventions.identifierKinds.contains(kind) {
                guard let value = form.identifiers[kind], !value.isEmpty else { continue }
                if setAsideIdentifiers[kind] == nil { setAsideIdentifiers[kind] = value }
                form.identifiers[kind] = ""
            }
            if let host = form.hostStationID, neighbours?.value?.first(where: { $0.id == host })?.operatorId == id {
                if setAsideHost == nil { setAsideHost = host }
                form.hostStationID = nil
            }
        }
        if clearsOwner { setOwner(nil) }
        form.operatorID = id
        updateConventions(newConventions)
        guard returns else { return }
        if form.hostStationID == nil, let live = station?.hostStationId,
           setAsideHost != nil || neighbours?.value?.first(where: { $0.id == live })?.operatorId == leaving {
            form.hostStationID = setAsideHost ?? live
        }
        restoreSetAsideNetworks(in: &form.cells)
        restoreSetAsideNetworks(in: &form.removedCells)
        setAsideHost = nil
        setAsideNetworks = [:]
    }

    func adoptOperator(_ id: Int?, conventions newConventions: EditConventions) {
        form.operatorID = id
        if let station, id != station.operatorId {
            for kind in StationIdentifierKind.allCases where !newConventions.identifierKinds.contains(kind) {
                if let value = station.identifier(kind)?.nonBlankValue { setAsideIdentifiers[kind] = value }
            }
        }
        updateConventions(newConventions)
    }

    func refreshConventions(_ newConventions: EditConventions) {
        let wasUntouched = !isTouched
        updateConventions(newConventions)
        if wasUntouched { markOpened() }
    }

    private func updateConventions(_ newConventions: EditConventions) {
        guard newConventions != conventions else { return }
        let oldLength = String(conventions.gnbidLength)
        let oldPrimary = conventions.primaryPlmn
        conventions = newConventions
        if form.operatorID == station?.operatorId { livePlmn = newConventions.primaryPlmn }
        if let primary = newConventions.primaryPlmn, primary != oldPrimary {
            setAside(primary, in: &form.cells)
            setAside(primary, in: &form.removedCells)
        }
        if newConventions.features != nil, !newConventions.allowsOwnerProposals { form.place.structure.ownerName = nil }
        for index in form.cells.indices where form.cells[index].cellID == nil && form.cells[index].values[.gnbidLength] == oldLength {
            form.cells[index].values[.gnbidLength] = String(newConventions.gnbidLength)
        }
        form.applyAreaCodeRule(newConventions)
    }

    private func setAside(_ plmn: String, in cells: inout [CellDraft]) {
        for index in cells.indices where cells[index].extraPlmns.contains(plmn) {
            cells[index].extraPlmns.removeAll { $0 == plmn }
            setAsideNetworks[cells[index].id, default: []].append(plmn)
        }
    }

    private func restoreSetAsideNetworks(in cells: inout [CellDraft]) {
        for index in cells.indices {
            guard let back = setAsideNetworks[cells[index].id] else { continue }
            cells[index].extraPlmns = CellNetworks.extra(cells[index].extraPlmns + back, besides: livePlmn)
        }
    }

    func setSiteID(_ text: String) {
        form.siteID = String(text.drop(while: { $0 == Self.siteIDForbiddenPrefix || $0.isWhitespace }).prefix(Self.siteIDMaxLength))
    }

    func setNotes(_ text: String) {
        form.notes = text
    }

    func setIdentifier(_ value: String, for kind: StationIdentifierKind) {
        form.identifiers[kind] = kind == .networksId ? value.digitsOnly : value
    }

    func copyIdentifiers(from sibling: Station) -> Bool {
        var copied = false
        func copy(_ value: String?, to kind: StationIdentifierKind) {
            guard let value, !value.isEmpty, conventions.identifierKinds.contains(kind) else { return }
            setIdentifier(value, for: kind)
            copied = true
        }
        copy(sibling.identifier(.networksId), to: .networksId)
        copy(sibling.identifier(.networksName), to: .networksName)
        copy(OperatorNameSuggestion.suggest(
            primaryPlmn: conventions.primaryPlmn,
            siteID: form.siteID.nonBlankValue ?? "",
            city: form.place.city.nonBlankValue,
            partnerName: sibling.identifier(.operatorName)
        ), to: .operatorName)
        return copied
    }

    func setBackhaulMedium(_ medium: BackhaulMedium?) {
        let old = form.backhaul.medium
        form.backhaul.medium = medium
        if medium != .microwave {
            form.backhaul.model = ""
        } else if old != .microwave, station?.backhaul?.medium == BackhaulMedium.microwave.rawValue {
            form.backhaul.model = station?.backhaul?.model ?? ""
        }
    }

    func setBackhaulSpeed(_ text: String) {
        form.backhaul.speed = String(text.digitsOnly.prefix(Self.backhaulSpeedMaxDigits))
    }

    func setBackhaulModel(_ text: String) {
        form.backhaul.model = text.limited(toUTF16: Self.backhaulModelMaxLength)
    }

    func setReviewerNote(_ text: String) {
        form.reviewerNote = text.limited(toUTF16: Self.reviewerNoteMaxLength)
    }

    func setHostStation(_ id: Int?) {
        form.hostStationID = id
    }

    func setNeighbours(_ state: LoadState<[Station]>?) {
        neighbours = state
    }

    func addSector(degrees: Int? = nil, key: String? = nil) {
        let id = key ?? nextSectorID()
        form.sectors.append(SectorDraft(id: id, sectorID: nil, azimuth: degrees.map(String.init) ?? "", originalAzimuth: nil))
    }

    private func nextSectorID() -> String {
        repeat { newSectorCounter += 1 } while form.sectors.contains { $0.id == DraftKey.newSector(newSectorCounter) }
        return DraftKey.newSector(newSectorCounter)
    }

    func setAzimuth(_ value: String, forSectorID id: String) {
        guard let index = form.sectors.firstIndex(where: { $0.id == id }) else { return }
        form.sectors[index].azimuth = value.digitsOnly
    }

    func removeSector(_ sector: SectorDraft) {
        if let id = sector.sectorID { form.deletedSectorIDs.insert(id) }
        form.sectors.removeAll { $0.id == sector.id }
        for index in form.cells.indices where form.cells[index].sectorRef == sector.ref {
            form.cells[index].sectorRef = nil
        }
    }

    func assignSectors(_ refByCellID: [String: SectorRef]) {
        for index in form.cells.indices {
            if let ref = refByCellID[form.cells[index].id] { form.cells[index].sectorRef = ref }
        }
    }

    func newCell(rat: Rat) -> CellDraft {
        let siblings = form.cells.filter { $0.rat == rat }
        let inherited = CellSchema.standalone(rat).nodeFields
        var values: [CellField: String] = [:]
        if let source = siblings.first(where: { sibling in inherited.contains { sibling.values[$0] != nil } }) {
            for field in inherited { values[field] = source.values[field] }
        }
        return .new(rat, conventions: conventions, sectorRef: form.sectors.first?.ref, bandID: siblings.first?.bandID, values: values, extraPlmns: siblings.first?.extraPlmns ?? [])
    }

    func editingCopy(of cell: CellDraft) -> CellDraft {
        guard let field = sharedAreaField(of: cell), let shared = form.sharedAreaValue(for: cell.rat) else { return cell }
        var copy = cell
        copy.values[field] = shared
        return copy
    }

    func saveCell(_ cell: CellDraft) {
        if let field = sharedAreaField(of: cell) {
            setSharedAreaCode(cell.values[field] ?? "", for: cell.rat)
        }
        if let index = form.cells.firstIndex(where: { $0.id == cell.id }) {
            form.cells[index] = cell
        } else if let sourceID = duplicateSources.removeValue(forKey: cell.id), let source = form.cells.firstIndex(where: { $0.id == sourceID }) {
            form.cells.insert(cell, at: source + 1)
        } else {
            form.cells.append(cell)
        }
        form.rederiveAreaCode(of: cell.rat, conventions)
    }

    func addCells(_ added: [CellDraft]) {
        form.cells.append(contentsOf: added)
        for rat in Set(added.map(\.rat)) { form.rederiveAreaCode(of: rat, conventions) }
    }

    func removeCell(_ cell: CellDraft) {
        if cell.cellID != nil, let index = form.cells.firstIndex(where: { $0.id == cell.id }) {
            form.removedCells.append(form.cells[index])
            form.removedPositions[cell.id] = index
        }
        form.cells.removeAll { $0.id == cell.id }
        form.rederiveAreaCode(of: cell.rat, conventions)
    }

    func restoreCell(_ cell: CellDraft) {
        guard form.removedCells.contains(where: { $0.id == cell.id }) else { return }
        form.removedCells.removeAll { $0.id == cell.id }
        var restored = editingCopy(of: cell)
        if let ref = restored.sectorRef, !form.sectors.contains(where: { $0.ref == ref }) { restored.sectorRef = nil }
        form.cells.insert(restored, at: min(form.removedPositions.removeValue(forKey: cell.id) ?? form.cells.count, form.cells.count))
        form.rederiveAreaCode(of: restored.rat, conventions)
    }

    func duplicateCell(_ cell: CellDraft) -> CellDraft {
        var values = cell.values
        for field in schema(of: cell).identityFields { values[field] = nil }
        let copy = CellDraft(rat: cell.rat, mode: cell.mode, bandID: cell.bandID, cellType: cell.cellType, values: values, isFlagOn: cell.isFlagOn, notes: cell.notes, extraPlmns: cell.extraPlmns)
        duplicateSources[copy.id] = cell.id
        return copy
    }

    func replaceCells(_ replacement: [CellDraft], removing removed: [CellDraft]) {
        for cell in removed {
            if let index = form.cells.firstIndex(where: { $0.id == cell.id }) { form.removedPositions[cell.id] = index }
        }
        form.cells = replacement
        form.removedCells.append(contentsOf: removed)
        form.rederiveAreaCodes(conventions)
    }

    func fillChannels(_ earfcnByCellID: [String: Int]) {
        for index in form.cells.indices {
            if let earfcn = earfcnByCellID[form.cells[index].id] { form.cells[index].values[.earfcn] = String(earfcn) }
        }
    }

    func setSharedAreaCode(_ value: String, for rat: Rat) {
        form.setSharedAreaCode(value, for: rat)
    }

    func unifyAreaCode(_ rat: Rat) {
        guard let field = rat.areaField else { return }
        var counts: [String: Int] = [:]
        var best: (value: String, count: Int)?
        for cell in form.carriers(of: rat) {
            guard let value = cell.values[field], Int(value) != nil else { continue }
            let count = (counts[value] ?? 0) + 1
            counts[value] = count
            if count > (best?.count ?? 0) { best = (value, count) }
        }
        setSharedAreaCode(best?.value ?? "", for: rat)
    }

    func setLatitude(_ text: String) {
        changePoint { $0.latitude = PointDraft.coordinateInput(text) }
    }

    func setLongitude(_ text: String) {
        changePoint { $0.longitude = PointDraft.coordinateInput(text) }
    }

    // Keeps every digit, the server joins a location only at its exact coordinates
    func setPoint(_ coordinate: CLLocationCoordinate2D) {
        changePoint {
            $0.latitude = Formatting.plainNumber(coordinate.latitude)
            $0.longitude = Formatting.plainNumber(coordinate.longitude)
        }
    }

    func returnToOwnLocation() {
        let original = originalPlace.point
        changePoint {
            $0.latitude = original.latitude
            $0.longitude = original.longitude
        }
    }

    func setMove(_ move: LocationMove) {
        form.place.point.move = move
    }

    func setRegion(_ region: Region) {
        let fromPoint = form.place.region.atPoint ?? (isMoved ? nil : originalPlace.region.id)
        form.place.region.id = region.id
        form.place.region.countryCode = region.countryCode
        form.place.region.isPicked = region.id != fromPoint
        form.place.region.isUnverified = false
    }

    var regionLookupFailed: Bool {
        regionFailedAt != nil && regionFailedAt == regionLookupPoint?.exactKey && !form.place.region.isPicked
    }

    func regionLookupDidFail(at point: CLLocationCoordinate2D) {
        guard let lookup = regionLookupPoint, lookup.isSame(as: point) else { return }
        regionFailedAt = point.exactKey
    }

    func retryRegionLookup() {
        regionFailedAt = nil
        regionLookupAttempt += 1
    }

    func applyRegion(_ region: Region, at point: CLLocationCoordinate2D) {
        guard let lookup = regionLookupPoint, lookup.isSame(as: point) else { return }
        regionFailedAt = nil
        regionAnsweredAt = point.exactKey
        var choice = form.place.region
        choice.atPoint = region.id
        if !choice.isPicked {
            choice.id = region.id
            choice.countryCode = region.countryCode
        }
        form.place.region = choice
    }

    // The server always stores a region, so only the one at the point tells if it was picked
    func adoptProposedRegion(_ regionID: Int, countryCode: String?, answer: RegionAnswer) {
        var choice = form.place.region
        choice.id = regionID
        choice.countryCode = countryCode
        choice.isPicked = true
        if isNewStation {
            switch answer {
            case let .found(region):
                regionAnsweredAt = form.place.point.coordinate?.exactKey
                choice.atPoint = region?.id
                choice.isPicked = region?.id != regionID
            case .unknown:
                choice.isUnverified = true
            }
        }
        form.place.region = choice
    }

    func setCity(_ text: String) {
        form.place.city = text.limited(toUTF16: PlaceDraft.cityMaxLength)
    }

    func setAddress(_ text: String) {
        form.place.address = text
    }

    func fillAddress(city: String?, address: String?) {
        if let city, !city.isEmpty { setCity(city) }
        if let address, !address.isEmpty { form.place.address = address }
    }

    func setStructureType(_ type: StructureType?) {
        form.place.structure.type = type
    }

    func setStructureNote(_ text: String) {
        form.place.structure.note = text.limited(toUTF16: StructureDraft.noteMaxLength)
    }

    func setOwner(_ id: Int?) {
        form.place.structure.ownerID = id
        form.place.structure.ownerName = nil
    }

    func proposeOwner(_ name: String) {
        guard let name = StructureDraft.proposedName(from: name) else { return }
        form.place.structure.ownerID = nil
        form.place.structure.ownerName = name
    }

    func adoptListedOwner(_ owners: [StructureOwner]) {
        guard let name = form.place.structure.ownerName else { return }
        let folded = TextFolding.fold(name)
        guard let owner = owners.first(where: { TextFolding.fold($0.name) == folded }) else { return }
        setOwner(owner.id)
    }

    func joinLocation(_ location: Location, stationCount: Int) {
        var joined = PlaceDraft(location)
        joined.point.move = form.place.point.move
        joined.point.joinedStationCount = stationCount
        if isNewStation, joined.point.locationID != form.place.point.locationID { form.hostStationID = nil }
        regionAnsweredAt = nil
        form.place = joined
    }

    private func changePoint(_ change: (inout PointDraft) -> Void) {
        var next = form.place
        change(&next.point)
        if let current = form.place.point.coordinate, let point = next.point.coordinate, current.isSame(as: point) {
            form.place = next
            return
        }
        if form.place.region.isUnverified {
            next.region.isPicked = false
            next.region.isUnverified = false
        }
        regionAnsweredAt = nil
        let original = originalPlace
        if joinsExistingLocation {
            next.region.id = original.region.id
            next.region.countryCode = original.region.countryCode
            next.region.isPicked = false
            next.city = original.city
            next.address = original.address
            next.structure = original.structure
        }
        if let point = next.point.coordinate, let location = station?.location, point.isSame(as: location.coordinate) {
            next.point.locationID = original.point.locationID
            if !next.region.isPicked {
                next.region.id = original.region.id
                next.region.countryCode = original.region.countryCode
            }
        } else {
            next.point.locationID = nil
        }
        next.region.atPoint = nil
        next.point.joinedStationCount = 0
        if isNewStation, next.point.locationID != form.place.point.locationID { form.hostStationID = nil }
        form.place = next
    }
}

enum RegionAnswer: Sendable {
    case unknown
    case found(Region?)
}
