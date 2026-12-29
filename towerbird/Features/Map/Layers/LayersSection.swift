import SwiftUI

struct LayersSection: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.mapSheetMetrics) private var metrics

    var body: some View {
        let store = app.mapStore
        let conditions = store.layerConditions
        let notes = store.layerNotes(under: conditions)
        let layers = MapSheetLayer.allCases
        VStack(alignment: .leading, spacing: metrics.underLayersHeading) {
            MapSheetHeading(title: "Layers")
                .padding(.horizontal, 20)
            LayerGrid(widestWord: LayerGrid.widestWord(in: layers.map(\.title), textSize: textSize, isBold: legibilityWeight == .bold)) {
                ForEach(layers) { layer in
                    LayerButton(layer: layer, conditions: conditions) { store.switchLayer(layer, on: $0) }
                }
            }
            .padding(.horizontal, 8)
            LayerNotes(notes: notes, offersSignIn: store.observed.layers.asksToSignInAgain)
                .padding(.horizontal, 20)
        }
        .announcesNew(notes)
    }
}
