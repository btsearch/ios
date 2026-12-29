import SwiftUI

struct CoverageActionButton: View {
    let place: CoveragePlace

    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isShown = app.mapStore.observed.coverage.isShown(place)
        let titleLines = dynamicTypeSize.fitsActionTiles ? 2 : 1
        Button {
            app.mapStore.setCoverageShown(!isShown, of: place)
        } label: {
            Label("Measured coverage", systemImage: isShown ? "checkmark" : "dot.radiowaves.left.and.right")
                .contentTransition(.symbolEffect(.replace))
                .labelStyle(PlaceActionLabelStyle(titleLines: titleLines, reservedLines: titleLines))
        }
        .buttonStyle(PlaceActionButtonStyle(isProminent: false, isSelected: isShown))
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}
