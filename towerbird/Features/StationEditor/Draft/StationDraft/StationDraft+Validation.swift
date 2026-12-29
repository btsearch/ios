import Foundation

extension StationDraft {
    func validationIssue(rules: CellRules) -> DraftIssue? {
        if let message = locationMessage ?? hostMessage ?? siteIDMessage ?? identifierMessage ?? backhaulMessage ?? sectorMessage ?? cellMessage(rules: rules) {
            return DraftIssue(message: message)
        }
        guard isNewStation else { return nil }
        if form.operatorID == nil || form.place.point.coordinate == nil { return DraftIssue(message: nil) }
        if form.siteID.nonBlankValue == nil, !form.cells.contains(where: namesStation) {
            return DraftIssue(message: Self.siteIDRequiredMessage, isToDo: true)
        }
        if needsPhotos, !photos.hasOwnPhotos {
            return DraftIssue(message: String(localized: "A new station without cells needs at least one photo."), isToDo: true)
        }
        return nil
    }

    // The server names a new station without an ID after its base station
    private func namesStation(_ cell: CellDraft) -> Bool {
        guard let field = schema(of: cell).siteField, let value = cell.number(field) else { return false }
        return value > 0
    }

    private static var siteIDRequiredMessage: String {
        let fields = Rat.known.compactMap { CellSchema.standalone($0).siteField?.label }
        return String(localized: "Station ID: required unless a cell has \(fields.formatted(.list(type: .or, width: .standard).locale(Self.appLocale))).")
    }

    private static var appLocale: Locale { Locale(identifier: Bundle.main.appLanguageCode) }

    var siteIDMessage: String? {
        guard isNewStation, form.siteID.count > Self.siteIDMaxLength else { return nil }
        return String(localized: "Station ID: at most \(Self.siteIDMaxLength) characters.")
    }

    var backhaulMessage: String? {
        guard form.backhaul.medium != nil, !form.backhaul.speed.isEmpty else { return nil }
        guard let speed = Int(form.backhaul.speed), (1...Self.maxBackhaulSpeed).contains(speed) else {
            return String(localized: "Speed: value from 1 to \(Self.maxBackhaulSpeed).")
        }
        return nil
    }

    var sectorMessage: String? {
        if form.sectors.count > Self.maxSectors { return String(localized: "At most \(Self.maxSectors) azimuths per station.") }
        var seen = Set<Int>()
        for sector in form.sectors {
            if sector.azimuth.isEmpty { return String(localized: "Enter an azimuth or remove the empty field.") }
            guard let degrees = sector.degrees, sector.direction != nil else {
                let validDegrees = Azimuth.validDegrees
                return String(localized: "Azimuth from \(String(validDegrees.lowerBound)) to \(String(validDegrees.upperBound - 1)) (\(String(Sector.omnidirectional)) = omnidirectional).")
            }
            if !seen.insert(degrees).inserted { return String(localized: "Azimuth \(degrees)° appears more than once.") }
        }
        return nil
    }

    var identifierMessage: String? {
        for kind in changedIdentifierKinds {
            let value = form.identifiers[kind]?.nonBlankValue ?? ""
            let label = kind.label(operator: conventions.operatorShortLabel)
            if kind == .networksId, value.count > Self.networksIDMaxDigits {
                return String(localized: "\(label): at most \(Self.networksIDMaxDigits) digits.")
            }
            if value.utf16.count > Self.identifierMaxLength {
                return String(localized: "\(label): at most \(Self.identifierMaxLength) characters.")
            }
        }
        return nil
    }

    func cellMessage(rules: CellRules) -> String? {
        for cell in form.cells {
            if cell.cellID == nil {
                if let message = newCellMessage(cell) { return message }
            } else if let field = missingStoredFields(cell).first {
                return String(localized: "Enter the \(cell.rat.name) \(field.label).")
            }
        }
        return clearedAreaCodeMessage ?? nrIdentityMessage ?? writtenCellIssue(rules: rules)
    }

    // An update has no way to clear the band
    func canKeep(_ cell: CellDraft, rules: CellRules) -> Bool {
        guard editorIssue(of: cell, rules: rules) == nil else { return false }
        guard cell.cellID == nil else {
            return (cell.bandID != nil || original(of: cell)?.bandId == nil) && missingStoredFields(cell).isEmpty
        }
        return newCellMessage(cell) == nil
    }

    private func missingStoredFields(_ cell: CellDraft) -> [CellField] {
        guard let original = original(of: cell), isEdited(cell) else { return [] }
        let schema = schema(of: cell)
        let required = cell.requiredFields
        return schema.fields.filter { field in
            guard required.contains(field), cell.number(field) == nil else { return false }
            return field != schema.cellIDField || !schema.mayLeaveCellIDUnknown(of: original)
        }
    }

    private func newCellMessage(_ cell: CellDraft) -> String? {
        if cell.bandID == nil { return String(localized: "Choose a band for each new cell.") }
        let required = cell.requiredFields
        let missing = schema(of: cell).fields.filter { required.contains($0) && cell.number($0) == nil }
        guard !missing.isEmpty else { return nil }
        let list = missing.map(\.label).formatted(.list(type: .and, width: .standard).locale(Self.appLocale))
        return String(localized: "New \(cell.rat.name) cells need \(list).")
    }

    private var clearedAreaCodeMessage: String? {
        for rat in Rat.known {
            guard let field = rat.areaField, let value = form.sharedAreaValue(for: rat), Int(value) == nil else { continue }
            let hadValue = form.carriers(of: rat).contains { original(of: $0)?.value(for: field) != nil }
            if hadValue { return String(localized: "Enter the \(rat.name) \(field.label).") }
        }
        return nil
    }

    private var nrIdentityMessage: String? {
        for cell in form.cells where cell.rat == .nr && !schema(of: cell).isNonStandalone && isIdentityChanged(cell) {
            let length = gnbidLength(of: cell)
            guard CellIdentity.gnbidLengths.contains(length) else { continue }
            if let gnbid = cell.number(.gnbid), !CellIdentity.fits(gnbid: gnbid, length: length) {
                return String(localized: "gNBID \(String(gnbid)) doesn't fit in \(length) bits.")
            }
            if let clid = cell.number(.clid), !CellIdentity.fits(clid: clid, gnbidLength: length) {
                return String(localized: "CLID \(String(clid)) is too large for a \(length)-bit gNBID.")
            }
        }
        return nil
    }

    private func isIdentityChanged(_ cell: CellDraft) -> Bool {
        guard let original = original(of: cell) else { return true }
        return [CellField.gnbid, .gnbidLength, .clid].contains { cell.number($0) != original.value(for: $0) }
    }
}
