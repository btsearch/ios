import SwiftUI

struct ListsView: View {
    @Environment(AppModel.self) private var app
    @State private var errorMessage: String?
    @State private var deleteErrorMessage: String?
    @State private var toast: String?
    @State private var isCreating = false

    private static let readableWidth: CGFloat = 380

    private struct LoadKey: Hashable {
        let isSignedIn: Bool
        let offersLists: Bool
        let revision: Int
    }

    private var loadKey: LoadKey? {
        guard app.selectedTab == .lists else { return nil }
        return LoadKey(isSignedIn: app.auth.isSignedIn, offersLists: app.offers(.lists), revision: app.lists.revision)
    }

    var body: some View {
        Group {
            if app.isTurnedOff(.lists) {
                ContentUnavailableView {
                    Label("Lists", systemImage: "list.star")
                } description: {
                    Text("This feature is turned off on \(app.server.host) right now.")
                }
            } else if !app.auth.isSignedIn {
                ContentUnavailableView {
                    Label("My Lists", systemImage: "list.star")
                } description: {
                    Text("Sign in with \(app.server.host) to keep stations on lists and get notified when they change.")
                        .frame(maxWidth: app.window.layout == .wide ? Self.readableWidth : nil)
                } actions: {
                    SignInButton()
                        .glassProminentButtonStyle()
                }
            } else if let lists = app.lists.all {
                PickList(pages: app.listsPages, current: updated) {
                    ForEach(lists) { list in
                        PickLink(route: .list(list)) {
                            ListRow(list: list)
                        }
                        .swipeActions(edge: .leading) {
                            Button("Show on Map", systemImage: "map") { showOnMap(list) }
                                .tint(.accentColor)
                        }
                        .contextMenu {
                            Button("Show on Map", systemImage: "map") { showOnMap(list) }
                        }
                    }
                    .onDelete { offsets in
                        let doomed = offsets.map { lists[$0] }
                        Task { await delete(doomed) }
                    }
                }
                .overlay {
                    if lists.isEmpty {
                        ContentUnavailableView {
                            Label("No Lists Yet", systemImage: "list.star")
                        } description: {
                            Text("Create a list, or open a station and tap Add to List.")
                        } actions: {
                            if app.lists.canCreate {
                                Button("Create List") { isCreating = true }
                            }
                        }
                    }
                }
                .refreshable { await load() }
            } else if let errorMessage {
                ListsLoadFailure(message: errorMessage) { Task { await load() } }
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Lists")
        .toolbar {
            if app.auth.isSignedIn, app.offers(.lists), app.lists.canCreate {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New List", systemImage: "plus") { isCreating = true }
                }
            }
        }
        .sheet(isPresented: $isCreating) {
            NewListSheet()
        }
        .errorAlert($deleteErrorMessage, title: "Couldn't Delete List")
        .toast($toast)
        .task(id: loadKey) {
            guard let loadKey, loadKey.isSignedIn, loadKey.offersLists else { return }
            await load(onlyIfStale: true)
        }
    }

    private func load(onlyIfStale: Bool = false) async {
        do {
            if onlyIfStale {
                try await app.lists.loadListsIfStale()
            } else {
                try await app.lists.loadLists()
            }
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            if app.lists.all == nil {
                errorMessage = error.localizedDescription
            } else {
                toast = .refreshFailure(error.localizedDescription)
            }
        }
    }

    private func showOnMap(_ list: UserList) {
        app.showOnMap(.list(list, coordinates: app.lists.knownCoordinates(of: list.id)))
    }

    private func updated(_ route: AppRoute) -> AppRoute {
        guard case let .list(picked) = route, let list = app.lists.list(picked.id) else { return route }
        return .list(list)
    }

    private func delete(_ doomed: [UserList]) async {
        do {
            try await app.lists.delete(doomed)
            if case let .list(picked) = app.listsPages.picked, doomed.contains(where: { $0.id == picked.id }) { app.listsPages.picked = nil }
        } catch {
            deleteErrorMessage = error.localizedDescription
        }
    }
}
