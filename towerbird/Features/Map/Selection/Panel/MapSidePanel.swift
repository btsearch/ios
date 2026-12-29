import SwiftUI

struct MapSidePanel: View {
    @Environment(AppModel.self) private var app
    @Environment(\.mapTab) private var mapTab

    var body: some View {
        let layout = app.window.map
        let isOpen = app.showsMapPanel && app.mapTab == mapTab
        let staysAboveBars = mapTab == .search && layout.hidesTabs(whenOpen: true, isExpanded: true)
        if layout.container == .sidePanel {
            GeometryReader { window in
                let safeArea = window.safeAreaInsets
                GeometryReader { geometry in
                    let room = layout.panelRoom(in: MapSpace(size: geometry.size, safeArea: safeArea), staysAboveBars: staysAboveBars)
                    ZStack(alignment: .bottomLeading) {
                        Color.clear
                            .allowsHitTesting(false)
                        if isOpen {
                            MapPanel(room: room)
                                .transition(.move(edge: .leading).combined(with: .opacity))
                        }
                    }
                    .environment(\.mapPanelPlace, .sidePanel(room))
                }
                .ignoresSafeArea(.container)
            }
            .animation(.snappy, value: isOpen)
        }
    }
}
