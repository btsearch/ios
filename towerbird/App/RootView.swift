import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.displayScale) private var displayScale
    @Environment(\.imagePipeline) private var images
    @State private var avatar: UIImage?

    private static let tabAvatarDiameter: CGFloat = 25

    var body: some View {
        TabView(selection: Binding(get: { app.selectedTab }, set: { app.select($0) })) {
            Tab("Map", systemImage: "map", value: AppTab.map) {
                PageStackView(pages: app.mapPages) {
                    MapScreen()
                        .toolbar(.hidden, for: .navigationBar)
                }
                // Outside the map's NavigationStack, which would take over the panel's pages
                .overlay { MapSidePanel() }
            }

            Tab("Stations", systemImage: "antenna.radiowaves.left.and.right", value: AppTab.stations) {
                ListAndPageView(pages: app.stationsPages) {
                    StationsView()
                } nothingPicked: {
                    NothingPicked(title: "No Station Picked", systemImage: "antenna.radiowaves.left.and.right", hint: "Pick a station from the list.")
                }
            }

            Tab("Lists", systemImage: "list.star", value: AppTab.lists) {
                ListAndPageView(pages: app.listsPages, hasList: app.auth.isSignedIn && !app.isTurnedOff(.lists)) {
                    ListsView()
                } nothingPicked: {
                    NothingPicked(title: "No List Picked", systemImage: "list.star", hint: "Pick a list to see its stations.")
                }
            }

            Tab(value: AppTab.you) {
                ListAndPageView(pages: app.you.pages) {
                    YouView()
                } nothingPicked: {
                    if app.auth.isSignedIn {
                        NothingPicked(title: "Nothing Picked", systemImage: "person.crop.circle", hint: "Pick an item on the left.")
                    } else {
                        GuestYouPage()
                            .navigationTitle("You")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
            } label: {
                Label {
                    Text("You")
                } icon: {
                    youIcon
                }
            }
            .badge(app.notifications.unreadCount)

            // Always present because iOS can't animate a tab button in or out
            Tab(value: AppTab.search, role: .search) {
                PageStackView(pages: app.searchPages) { SearchTab() }
                    .overlay { LiveMapSearchOverlay() }
            }
        }
        .tabBarBehaviors()
        .tracksWindowLayout(in: app.window)
        .keyCommand("Search", KeyboardShortcut("f"), isEnabled: app.selectedTab != .search) { app.select(.search) }
        .modifier(LiveSearchTracking())
        .task(id: app.auth.me) {
            guard let me = app.auth.me else {
                avatar = nil
                return
            }
            avatar = await AvatarImage.image(for: me, diameter: Self.tabAvatarDiameter, scale: displayScale, pipeline: images)
        }
        .overlay {
            if app.selectedTab != .you {
                if app.catalog.settings?.isMaintenanceMode == true {
                    maintenance
                } else if !app.auth.isSignedIn, app.catalog.settings?.isSignInRequired == true || app.mapStore.isRefusedToGuests {
                    GuestWelcome()
                }
            }
        }
    }

    private var maintenance: some View {
        ContentUnavailableView {
            Label("Maintenance in Progress", systemImage: "wrench.and.screwdriver")
        } description: {
            Text("\(app.server.host) is down for maintenance.")
        } actions: {
            Button("Check Again") {
                Task { await app.catalog.reloadSettings() }
            }
            .buttonStyle(.borderedProminent)
            if !app.server.isOfficial {
                Button("Change Server") { app.openServerSettings() }
            }
        }
        .background(Color(uiColor: .systemBackground))
    }

    // Tab items only take a plain image, and `.original` keeps its colours
    private var youIcon: Image {
        if let avatar {
            Image(uiImage: avatar).renderingMode(.original)
        } else {
            Image(systemName: "person.crop.circle")
        }
    }
}

private extension View {
    @ViewBuilder
    func tabBarBehaviors() -> some View {
        if #available(iOS 26, *) {
            tabViewSearchActivation(.searchTabSelection)
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}
