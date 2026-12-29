import MapKit
import SwiftUI

struct ReceiverPicker: View {
    let stationCoordinate: CLLocationCoordinate2D
    let onPick: (CLLocationCoordinate2D) -> Void

    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var point: CLLocationCoordinate2D?

    private static let startSpan: CLLocationDistance = 4000
    private static let stationColor: UInt32 = 0xFF3B30

    init(stationCoordinate: CLLocationCoordinate2D, point: CLLocationCoordinate2D?, onPick: @escaping (CLLocationCoordinate2D) -> Void) {
        self.stationCoordinate = stationCoordinate
        self.onPick = onPick
        _point = State(initialValue: point)
    }

    var body: some View {
        let basemap = settings.basemap(in: colorScheme)
        NavigationStack {
            PlacePickerMap(
                basemap: basemap,
                start: MKCoordinateRegion(center: stationCoordinate, latitudinalMeters: Self.startSpan, longitudinalMeters: Self.startSpan),
                pins: [stationPin],
                markedPoint: point,
                markedLabel: String(localized: "Receiver"),
                showsUserLocation: app.location.isGranted,
                tapped: { _, coordinate in
                    if !coordinate.isSame(as: stationCoordinate) { point = coordinate }
                }
            )
            .ignoresSafeArea(edges: .bottom)
            .safeAreaInset(edge: .bottom, alignment: .leading) {
                MapCreditsLine(credit: basemap.credit, isDark: basemap.isDark)
                    .padding(.horizontal, 16)
            }
            .navigationTitle("Tap to Place the Receiver")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") {
                        if let point { onPick(point) }
                        dismiss()
                    }
                    .disabled(point == nil)
                }
            }
        }
    }

    private var stationPin: PlacePickerMap.Pin {
        .init(
            id: 0,
            latitude: stationCoordinate.latitude,
            longitude: stationCoordinate.longitude,
            image: .dot(colors: [Self.stationColor], ring: .standard, isSelected: false),
            label: String(localized: "Station")
        )
    }
}
