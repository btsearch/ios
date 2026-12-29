import SwiftUI

struct MapSelectionSheet: View {
    let presented: PresentedSelection?

    @Environment(AppModel.self) private var app
    @State private var contentHeight: CGFloat?

    var body: some View {
        @Bindable var store = app.mapStore
        FittedSelection(presented: presented, contentHeight: $contentHeight)
            .modifier(FittedDetents(isOn: true, fitted: restingDetent, offersMore: true, keepsBackgroundInteractive: true, isExpanded: $store.isSheetExpanded))
    }

    private var restingDetent: PresentationDetent {
        guard presented?.selection.isPlace == true, let contentHeight, let fitted = app.mapStore.controller.sheetHeight(fitting: contentHeight) else { return .medium }
        return .height(fitted)
    }
}
