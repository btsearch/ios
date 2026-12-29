import CoreText
import SwiftUI

struct LayerSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @State private var mapZoom: Double?
    @State private var restoredDefaults = 0

    var body: some View {
        @Bindable var store = app.mapStore
        let preferences = store.layerPreferences

        PanelForm {
            Section {
                AzimuthWedgePreview(length: preferences.azimuthLength, spread: preferences.azimuthSpread, showsValues: preferences.showsAzimuthValues)
                zoomSlider(for: .azimuths)
                CommitSlider("Length", value: $store.layerPreferences.azimuthLength, in: MapLayerPreferences.azimuthLengthRange, step: 50, resetID: restoredDefaults) {
                    Formatting.preciseDistance($0, units: units)
                }
                CommitSlider("Spread", value: $store.layerPreferences.azimuthSpread, in: MapLayerPreferences.azimuthSpreadRange, step: 5, resetID: restoredDefaults) {
                    $0 == 0 ? String(localized: "Lines", comment: "Azimuth spread of zero: sectors drawn as plain lines, not wedges") : String(localized: "\(Int($0))°")
                }
                Toggle(isOn: $store.layerPreferences.showsAzimuthValues) {
                    Text("Azimuth values")
                    Text("Show the direction in degrees on each wedge")
                }
            } header: {
                Text("Azimuths")
            } footer: {
                if let mapZoom {
                    Text("The map is at zoom \(Int(mapZoom.rounded(.down))) now.", comment: "Under the minimum zoom sliders, the zoom level the map shows right now")
                }
            }

            Section("Microwave links") {
                zoomSlider(for: .microwaveLinks)
                CommitSlider("Microwave link limit on the map", value: doubleBinding($store.layerPreferences.microwaveLinksLimit), in: MapLayerPreferences.microwaveLinksLimitRange, step: 10, resetID: restoredDefaults) {
                    Int($0).formatted(.number.grouping(.never))
                }
            }

            Section("Planned EMF") {
                zoomSlider(for: .plannedEMF)
            }

            MyTrailsSection()

            Section {
                CommitSlider("Station limit on the map", value: doubleBinding($store.layerPreferences.stationsLimit), in: MapLayerPreferences.stationsLimitRange, step: 10, resetID: restoredDefaults) {
                    Int($0).formatted(.number.grouping(.never))
                }
            } header: {
                Text("Stations")
            } footer: {
                Text("Fewer locations draw faster on older iPhones. Zoom in to see the rest.")
            }

            Section {
                Button("Restore Defaults") {
                    restoredDefaults += 1
                    withAnimation { store.layerPreferences = MapLayerPreferences() }
                }
                .disabled(preferences == MapLayerPreferences())
            }
        }
        .sidePanelPage()
        .navigationTitle("Layer Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { mapZoom = app.mapStore.zoom }
    }

    private func zoomSlider(for layer: MapLayer) -> some View {
        @Bindable var store = app.mapStore
        return CommitSlider("Minimum zoom", value: $store.layerPreferences[dynamicMember: layer.minZoom], in: layer.minZoomRange, step: 1, resetID: restoredDefaults) {
            Int($0).formatted()
        }
    }

    private func doubleBinding(_ value: Binding<Int>) -> Binding<Double> {
        Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0) })
    }
}

private struct AzimuthWedgePreview: View {
    let length: Double
    let spread: Double
    let showsValues: Bool

    private static let height: CGFloat = 120
    private static let bearings = [0, 120, 240]

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let range = MapLayerPreferences.azimuthLengthRange
            let share = (length - range.lowerBound) / (range.upperBound - range.lowerBound)
            let radius = size.height / 2 * (0.35 + 0.65 * share.squareRoot())
            let color = Color.accentColor
            for bearing in Self.bearings {
                if spread == 0 {
                    var path = Path()
                    path.move(to: center)
                    path.addLine(to: CompassPlane.point(bearing: Double(bearing), distance: radius, from: center))
                    context.stroke(path, with: .color(color), lineWidth: 2)
                } else {
                    let path = CompassPlane.wedge(center: center, radius: radius, bearing: Double(bearing), spread: spread)
                    context.fill(path, with: .color(color.opacity(0.24)))
                    context.stroke(path, with: .color(color.opacity(0.85)), lineWidth: 1.25)
                }
                if showsValues {
                    let label = Text(verbatim: Azimuth.degrees(bearing).degreesLabel)
                        .font(Font(AzimuthLabelStyle.baseFont as CTFont))
                        .foregroundStyle(Color(uiColor: .label))
                    context.draw(label, at: CompassPlane.point(bearing: Double(bearing), distance: radius * AzimuthLabelStyle.positionAlongWedge, from: center))
                }
            }
            let dot = Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12))
            context.fill(dot, with: .color(color))
            context.stroke(dot, with: .color(.white), lineWidth: 2)
        }
        .frame(height: Self.height)
        .accessibilityHidden(true)
    }
}
