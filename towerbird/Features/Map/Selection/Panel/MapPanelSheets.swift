import SwiftUI

// One sheet for all content, because iOS gets the size wrong when one replaces another
struct MapPanelSheets: ViewModifier {
    let place: MapPanelPlace

    @Environment(AppModel.self) private var app
    @Environment(\.mapTab) private var mapTab
    @State private var hasRoomForTools = false

    private static let dismissal = Duration.milliseconds(600)

    func body(content: Content) -> some View {
        let store = app.mapStore
        content
            .sheet(isPresented: Binding(get: { showsPanel }, set: { if !$0 { panelDidClose() } })) {
                Group {
                    if case let .leadingSheet(room) = place {
                        MapPanel(room: room)
                    } else {
                        MapSelectionSheet(presented: store.presented)
                    }
                }
                .environment(\.mapPanelPlace, place)
            }
            .toolSheet(.filters)
            .toolSheet(.layers)
            .toolSheet(.trails)
            .toolSheet(.coverage)
            .task(id: place.isLeadingSheet) {
                hasRoomForTools = false
                guard place.isLeadingSheet else { return }
                if store.panel != nil { try? await Task.sleep(for: Self.dismissal) }
                if !Task.isCancelled { hasRoomForTools = true }
            }
    }

    private var showsPanel: Bool {
        guard app.mapTab == mapTab else { return false }
        return switch app.window.map.container {
        case .bottomSheet: app.showsMapSelection
        case .leadingSheet: app.showsMapPanel && (app.mapStore.panel == nil || hasRoomForTools)
        case .sidePanel: false
        }
    }

    private func panelDidClose() {
        let store = app.mapStore
        guard app.isMapVisible, app.mapTab == mapTab else { return }
        switch app.window.map.container {
        case .bottomSheet: store.select(nil)
        case .leadingSheet: store.closePanel()
        case .sidePanel: break
        }
    }
}

private extension View {
    func toolSheet(_ tool: MapStore.Panel) -> some View {
        modifier(ToolSheet(tool: tool))
    }
}

private struct ToolSheet: ViewModifier {
    let tool: MapStore.Panel

    @Environment(AppModel.self) private var app
    @Environment(\.mapTab) private var mapTab

    private var isOffered: Bool { app.window.map.container == .bottomSheet && mapTab == .map }

    func body(content: Content) -> some View {
        let store = app.mapStore
        content.sheet(isPresented: Binding(
            get: { store.panel == tool && isOffered },
            set: { if !$0, store.panel == tool, isOffered { store.panel = nil } }
        )) {
            MapToolPanel(tool: tool)
        }
    }
}
