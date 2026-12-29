import SwiftUI

struct SearchTab: View {
    @Environment(AppModel.self) private var app
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        surface
            .searchable(
                text: Binding(get: { app.search.text }, set: { app.search.updateText($0) }),
                tokens: Binding(get: { app.search.tokens }, set: { app.search.updateTokens($0) }),
                placement: searchPlacement,
                prompt: "Stations, places, IDs"
            ) { token in
                Text(verbatim: token.label)
            }
            .searchFocused($isSearchFocused)
            // Tokens added from the panel overlap until the field is focused
            .onChange(of: app.search.tokens) {
                if app.selectedTab == .search, !isSearchFocused { isSearchFocused = true }
            }
            .onChange(of: app.selectedTab, initial: true) { _, tab in
                guard tab == .search else { return }
                if #unavailable(iOS 26) {
                    Task { isSearchFocused = true }
                }
            }
            .onChange(of: app.showsSearchOverMap && app.showsMapPanel) { _, isOpen in
                if isOpen { isSearchFocused = false }
            }
            .onChange(of: isSearchFocused) {
                if isSearchFocused, app.showsSearchOverMap { app.mapStore.closeEverything() }
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .onSubmit(of: .search) { app.search.submit() }
    }

    @ViewBuilder
    private var surface: some View {
        switch app.search.surface {
        case .stations:
            StationsSearchScreen()
        case .map:
            Group {
                if app.hasLiveSearch {
                    LiveMapSearchScreen()
                } else {
                    MapSearchScreen()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var searchPlacement: SearchFieldPlacement {
        if #available(iOS 26, *) { return .automatic }
        if app.hasLiveSearch, app.window.layout == .wide { return .automatic }
        return .navigationBarDrawer(displayMode: .always)
    }
}
