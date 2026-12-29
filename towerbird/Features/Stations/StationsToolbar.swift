import SwiftUI

extension View {
    func stationsToolbar(model: StationsModel, list: StationsList) -> some View {
        modifier(StationsToolbar(model: model, list: list))
    }
}

private struct StationsToolbar: ViewModifier {
    let model: StationsModel
    @Bindable var list: StationsList

    @Environment(AppModel.self) private var app

    private static let popoverSize = CGSize(width: 380, height: 716)

    func body(content: Content) -> some View {
        let isWide = app.window.layout == .wide
        content
            .navigationTitle("Stations")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    MapFiltersMenu(context: { model.filterContext }, open: { list.isShowingFilters = true }) { count in
                        FilterGlyph(activeCount: count)
                    }
                }
            }
            // Beside the column, so the list stays in view
            .popover(isPresented: isWide ? $list.isShowingFilters : .constant(false), attachmentAnchor: .point(.topTrailing), arrowEdge: .leading) {
                filters
                    .environment(\.hasSolidRows, true)
                    .frame(idealWidth: Self.popoverSize.width, idealHeight: Self.popoverSize.height)
                    .presentationBackground(Color(uiColor: .systemGroupedBackground))
            }
            .sheet(isPresented: isWide ? .constant(false) : $list.isShowingFilters) {
                filters
                    .presentationDetents([.medium, .large])
            }
    }

    private var filters: some View {
        FiltersSheet(context: { model.filterContext }, close: { list.isShowingFilters = false })
    }
}
