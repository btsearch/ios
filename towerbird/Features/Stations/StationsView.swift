import SwiftUI

struct StationsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let model = app.stations
        let list = model.browsing
        let query = model.query(for: list)
        let filters = model.filters

        PickList(pages: app.stationsPages) {
            if !filters.query.isEmpty {
                Section {
                    HStack(spacing: 10) {
                        Label {
                            Text(filters.query)
                                .lineLimit(1)
                        } icon: {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Button("Clear") { model.filters.query = "" }
                            .buttonStyle(.borderless)
                    }
                } footer: {
                    Text("The search shown on the map also narrows this list.")
                }
            }

            StationResults(list: list, wanted: query)
        }
        .listSectionSpacing(.compact)
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            StationsEmptyState(list: list, wanted: query) { Task { await model.reload(list) } }
        }
        .stationsToolbar(model: model, list: list)
        .loadsStations(into: list)
    }
}
