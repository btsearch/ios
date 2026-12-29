import SwiftUI

@MainActor
final class NewStationEditor: Identifiable {
    fileprivate var session: EditorSession?
}

struct NewStationEditorView: View {
    enum Start {
        case blank
        case register(OfficialSite)
    }

    let start: Start
    let editor: NewStationEditor
    var onShowSubmissions: (() -> Void)?
    let onSubmitted: () -> Void

    @Environment(AppModel.self) private var app

    private static let bandPlanWait: Duration = .seconds(5)

    private var slot: KeptFormSlot {
        switch start {
        case .blank: .newStation
        case let .register(site): .newStation(fromRegisterSite: site.id)
        }
    }

    var body: some View {
        EditorLoader(title: "New Station", failureTitle: "Couldn't Load Operators and Bands", failureImage: "exclamationmark.triangle", load: load) { session in
            EditStationView(session: session, onShowSubmissions: onShowSubmissions)
        }
    }

    private func load() async throws -> EditorSession {
        if let session = editor.session { return session }
        let session = EditorSession(draft: try await draft(), slot: slot, onSubmitted: onSubmitted)
        editor.session = session
        return session
    }

    private func draft() async throws -> StationDraft {
        let catalog = app.catalog
        guard await catalog.loadEditLookups() else { throw EditorLoadFailure(String(localized: "Check your connection and try again.")) }
        switch start {
        case .blank:
            let conventions = catalog.editConventions(for: EditSubject(station: nil, operatorID: nil, regionCountry: nil))
            return StationDraft(newStationWith: conventions, operatorID: nil)
        case let .register(site):
            let siteCountry = catalog.countryCode(of: site)
            if let siteCountry { await catalog.waitForBandPlan(siteCountry, timeout: Self.bandPlanWait) }
            let subject = EditSubject(newStationFrom: site)
            let conventions = catalog.editConventions(for: subject)
            let draftCountry = catalog.countryCode(of: subject)
            let cells = RegisterCells.cells(for: site.permits ?? [], catalog: catalog, countryCode: draftCountry == siteCountry ? siteCountry : nil, conventions: conventions)
            return StationDraft(newStationFrom: site, cells: cells, conventions: conventions)
        }
    }
}
