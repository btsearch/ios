import SwiftUI

extension View {
    func loadsStations(into list: StationsList) -> some View {
        modifier(StationsLoading(list: list))
    }
}

private struct StationsLoading: ViewModifier {
    let list: StationsList

    @Environment(AppModel.self) private var app
    @State private var toast: String?
    @State private var isOnScreen = false

    func body(content: Content) -> some View {
        let model = app.stations
        let query = model.query(for: list)

        content
            .onAppear { isOnScreen = true }
            .onDisappear { isOnScreen = false }
            .toast($toast)
            .refreshable {
                let failure = await model.reload(list)
                showRefreshFailure(failure)
            }
            .task { app.location.start() }
            // Tabs stay alive in the background
            .task(id: isOnScreen ? query : nil) {
                guard isOnScreen, let query else { return }
                let failure = await model.load(query, into: list)
                showRefreshFailure(failure)
            }
    }

    private func showRefreshFailure(_ failure: String?) {
        guard let failure, !list.stations.isEmpty else { return }
        toast = .refreshFailure(failure)
    }
}
