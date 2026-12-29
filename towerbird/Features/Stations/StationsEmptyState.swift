import SwiftUI

struct StationsEmptyState: View {
    let list: StationsList
    let wanted: StationsQuery?
    let retry: () -> Void

    @Environment(AppModel.self) private var app
    @State private var bandsFailed = false

    var body: some View {
        let lacksBands = app.stations.lacksBands(list)
        if list.stations.isEmpty {
            Group {
                if list.isLoading {
                    ProgressView()
                } else if lacksBands, bandsFailed {
                    LoadFailureView(
                        title: "Couldn't Load Operators and Bands",
                        systemImage: "exclamationmark.triangle",
                        message: String(localized: "Couldn't load the lists of operators and bands. Check your connection and try again."),
                        retry: { Task { await loadBands() } }
                    )
                } else if let errorMessage = list.errorMessage(for: wanted) {
                    LoadFailureView(title: "Couldn't Load Stations", systemImage: "antenna.radiowaves.left.and.right.slash", message: errorMessage, retry: retry)
                } else if wanted == nil || wanted != list.loadedQuery {
                    ProgressView()
                } else if let wanted, !wanted.filters.searchText.isEmpty {
                    ContentUnavailableView.search(text: wanted.filters.searchText)
                } else {
                    ContentUnavailableView(wanted?.coordinate == nil ? "No Stations" : "No Stations Nearby", systemImage: "antenna.radiowaves.left.and.right", description: Text("Try fewer filters."))
                }
            }
            .task(id: lacksBands) {
                if lacksBands { await loadBands() }
            }
        }
    }

    private func loadBands() async {
        bandsFailed = false
        await app.catalog.load()
        bandsFailed = app.catalog.bands.isEmpty
    }
}
