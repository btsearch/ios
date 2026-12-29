import SwiftUI

extension EnvironmentValues {
    // Search has a map of its own beside the Map tab's
    @Entry var mapTab = AppTab.map
}

struct LiveMapSearchScreen: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        MapScreen()
            .environment(\.mapTab, .search)
            .ignoresSafeArea(.keyboard)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .overlay {
                if #unavailable(iOS 26) { LiveMapSearchPanel() }
            }
            .onChange(of: app.search.source, initial: true) { app.mapSearch.searchAgainIfSourceChanged() }
    }
}

// Outside the NavigationStack, whose empty bar takes the touches, except on iOS 18 where it holds the field
struct LiveMapSearchOverlay: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if app.hasLiveSearch {
            ZStack {
                if #available(iOS 26, *) { LiveMapSearchPanel() }
                MapSidePanel()
                    .environment(\.mapTab, .search)
            }
        }
    }
}

private struct LiveMapSearchPanel: View {
    @Environment(AppModel.self) private var app
    @State private var isKeyboardVisible = false

    private static let smallestHeight: CGFloat = 120
    private static let roomForTwoUsualRows: CGFloat = 176

    var body: some View {
        let layout = app.window.map
        let isOpen = !app.showsMapPanel
        GeometryReader { window in
            let safeArea = window.safeAreaInsets
            let freeHeight = window.size.height
            GeometryReader { geometry in
                let height = geometry.size.height
                let room = layout.panelRoom(in: MapSpace(size: geometry.size, safeArea: safeArea))
                let bottom = max(room.page.bottom, height - safeArea.top - freeHeight + fieldRoom(isPad: layout.isPad))
                let top = cardTop(in: room, safeArea: safeArea, bottom: bottom, height: height)
                let tallest = height - top - bottom
                MapSearchCard(tallest: tallest)
                    .environment(\.hasTightRows, layout.isPhoneSideways && tallest < Self.roomForTwoUsualRows)
                    .frame(width: MapPanelRoom.width)
                    .padding(.leading, room.leading)
                    .padding(.top, top)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .ignoresSafeArea()
        }
        // Stays in place under an open station to keep its scroll position
        .opacity(isOpen ? 1 : 0)
        .allowsHitTesting(isOpen)
        .accessibilityHidden(!isOpen)
        .animation(.snappy, value: isOpen)
        .tracksKeyboard($isKeyboardVisible)
    }

    private func fieldRoom(isPad: Bool) -> CGFloat {
        if isPad { return isKeyboardVisible ? 8 : 0 }
        return MapSearchCard.fieldRoom(isKeyboardVisible: isKeyboardVisible)
    }

    private func cardTop(in room: MapPanelRoom, safeArea: EdgeInsets, bottom: CGFloat, height: CGFloat) -> CGFloat {
        var top = room.page.top
        if #unavailable(iOS 26) { top = max(top, safeArea.top) }
        // On a half-folded Duo the keyboard takes the half the panel uses
        guard height - top - bottom < Self.smallestHeight else { return top }
        return min(top, max(safeArea.top, 8))
    }
}

struct LiveSearchTracking: ViewModifier {
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content
            .onChange(of: app.showsSearchOverMap, initial: true) { _, isShown in app.mapStore.isUnderSearchResults = isShown }
            .onChange(of: app.hasLiveSearch) { app.liveSearchDidChange() }
    }
}
