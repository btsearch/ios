import Foundation

enum SubmissionEditability {
    case inApp, onWeb, closed, unknown

    var offersEditor: Bool { self == .inApp || self == .unknown }
}

extension Submission {
    @MainActor
    func editability(live: Station?, catalog: Catalog) -> SubmissionEditability {
        guard isPending else { return .closed }
        guard carriesOnlyKnownFields else { return .onWeb }
        switch action {
        case .create:
            guard stationId == nil else { return .onWeb }
            guard catalog.isLoaded else { return .unknown }
            guard let operatorID = changes.station?.operatorId, catalog.operatorInfo(operatorID) != nil else { return .onWeb }
            return editability(of: EditSubject(reopening: self, live: nil, catalog: catalog), live: nil, catalog: catalog)
        case .update, .delete:
            guard stationId != nil, let station = live ?? station else { return .onWeb }
            let subject = EditSubject(reopening: self, live: station, catalog: catalog)
            if subject.changesOperator {
                guard catalog.isLoaded else { return .unknown }
                guard catalog.operatorInfo(subject.operatorID) != nil else { return .onWeb }
            }
            return editability(of: subject, live: live, catalog: catalog)
        case .other:
            return .onWeb
        }
    }

    @MainActor
    private func editability(of subject: EditSubject, live: Station?, catalog: Catalog) -> SubmissionEditability {
        let conventions = catalog.editConventions(for: subject)
        if changes.station?.hostStationId != nil, !conventions.allowsHostStations { return .onWeb }
        let created = changes.cells.filter { $0.action == .create }
        if created.contains(where: { Self.hasHiddenField($0, live: nil, features: conventions.features) }) { return .onWeb }
        let updated = changes.cells.filter { $0.action == .update }
        guard !updated.isEmpty else { return .inApp }
        guard let live else { return .unknown }
        let liveCells = Dictionary((live.cells ?? []).map { ($0.id, $0) }) { first, _ in first }
        let hidesField = updated.contains { entry in
            guard let cell = entry.id.flatMap({ liveCells[$0] }) else { return false }
            return Self.hasHiddenField(entry, live: cell, features: conventions.features)
        }
        return hidesField ? .onWeb : .inApp
    }

    // A save resends whole parts, so anything the draft can't hold would be lost
    private var carriesOnlyKnownFields: Bool {
        if changes.cells.contains(where: { $0.action == .create && !Rat.known.contains($0.rat ?? .other) }) { return false }
        return !(changes.station?.identifiers ?? []).contains { StationIdentifierKind(rawValue: $0.kind) == nil }
    }

    private static func hasHiddenField(_ cell: CellEntry, live: Cell?, features: Country.Features?) -> Bool {
        guard let rat = cell.rat ?? live?.rat, rat != .other else { return false }
        let schema = CellSchema(rat: rat, mode: cell.mode ?? live?.mode, features: features)
        let hidden = Set(CellField.allCases).subtracting(schema.fields).subtracting(schema.ignoredFields)
        return cell.values.contains { field, proposed in
            guard hidden.contains(field), let value = proposed.value else { return false }
            return live.map { $0.value(for: field) != value } ?? true
        }
    }

    @MainActor
    func ownersCountry(live: Station?, catalog: Catalog) -> String? {
        countryCode ?? catalog.countryCode(of: EditSubject(reopening: self, live: live ?? station, catalog: catalog))
    }
}
