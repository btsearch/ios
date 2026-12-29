import SwiftUI

struct ExistingStationEditor: View {
    let stationID: Int

    @Environment(AppModel.self) private var app

    var body: some View {
        EditorLoader(title: "Edit Station", failureTitle: "Couldn't Load Station", failureImage: "antenna.radiowaves.left.and.right", load: load) { session in
            EditStationView(session: session, onShowSubmissions: nil)
        }
    }

    private func load() async throws -> EditorSession {
        EditorSession(station: try await app.records.stations.value(for: stationID), catalog: app.catalog) {}
    }
}
