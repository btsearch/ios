import CoreLocation
import SwiftUI

struct UserLocationSheet: View {
    let fitHeight: (CGFloat) -> Void
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units

    var body: some View {
        let location = app.location.location ?? app.mapStore.controller.userLocation
        PlaceSheet(
            heading: PlaceHeading(title: String(localized: "Your location")),
            coordinate: location?.coordinate,
            isLoading: location == nil,
            close: close,
            fitHeight: fitHeight
        ) {
            if let accuracy = location?.horizontalAccuracy, accuracy >= 0 {
                Text("Accuracy: ±\(Formatting.height(accuracy, units: units))", comment: "How precise the user's location fix is, such as Accuracy: ±12 m")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } actions: { coordinate in
            PlaceActions(coordinate: coordinate, share: .link(app.server.mapPage(latitude: coordinate.latitude, longitude: coordinate.longitude, zoom: MapFraming.place.zoom)))
        } content: {
            if location == nil {
                PlaceSheetProgress()
            }
        }
        .task { app.location.start() }
    }
}
