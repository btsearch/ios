import SwiftUI

struct MapToolPanel: View {
    let tool: MapStore.Panel

    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let store = app.mapStore
        switch tool {
        case .filters:
            FiltersSheet(context: { store.filterContext }, close: close)
                .modifier(PagePanel())
        case .layers:
            MapLayersSheet(close: close)
        case .trails:
            TrailsSheet(isDark: isMapDark, close: close)
        case .coverage:
            CoverageSheet(isDark: isMapDark, close: close)
        }
    }

    private var isMapDark: Bool { settings.basemap(in: colorScheme).isDark }

    private func close() {
        app.mapStore.panel = nil
    }
}

private struct PagePanel: ViewModifier {
    @Environment(\.mapPanelPlace) private var place

    func body(content: Content) -> some View {
        if place == .bottomSheet {
            content
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        } else {
            content
                .environment(\.hasSolidRows, true)
                .raisedPage()
        }
    }
}
