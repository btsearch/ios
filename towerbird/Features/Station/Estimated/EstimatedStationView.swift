import SwiftUI

struct EstimatedStationView: View {
    let model: EstimatedStationModel
    let show: (Int) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        StationPanel(model: model, source: nil) { record in
            switch record {
            case let .shown(point, station):
                EstimatedStationPage(model: model, point: point, station: station, show: show)
            case let .split(stations, before):
                SplitStationPage(model: model, stations: stations, before: before)
            case .gone:
                ContentUnavailableView {
                    Label("This station is no longer available", systemImage: "antenna.radiowaves.left.and.right.slash")
                } description: {
                    Text("New measurements may have changed the estimate.")
                } actions: {
                    Button("Close", action: close)
                }
            }
        }
        .onChange(of: model.isSwitchedOff, initial: true) {
            if model.isSwitchedOff { close() }
        }
    }

    private func close() {
        if app.isMapVisible {
            app.mapStore.select(nil)
        } else {
            dismiss()
        }
    }
}
