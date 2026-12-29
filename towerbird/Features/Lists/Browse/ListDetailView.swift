import SwiftUI

struct ListDetailView: View {
    let list: UserList

    @Environment(\.pageStates) private var states
    @State private var holder = PageStateHolder<ListPage>()

    var body: some View {
        ListPageView(list: list, page: holder.value(for: .list(list), in: states) { ListPage() })
    }
}

private struct ListPageView: View {
    let list: UserList
    @Bindable var page: ListPage

    @Environment(AppModel.self) private var app
    @State private var errorMessage: String?
    @State private var actionError: String?
    @State private var toast: String?

    private var current: UserList { app.lists.list(list.id) ?? list }
    private var entries: [ListEntry]? { app.lists.entries[list.id] }

    var body: some View {
        List {
            if let description = current.description, !description.isEmpty {
                Section {
                    Text(description)
                        .foregroundStyle(.secondary)
                }
            }
            if let entries {
                let places = ListMapPreview.places(of: entries, catalog: app.catalog)
                if !places.isEmpty {
                    Section {
                        ListMapPreview(places: places) { showOnMap() }
                            .listRowInsets(EdgeInsets())
                    }
                }
                let shown = page.sort.sorted(entries, catalog: app.catalog)
                Section {
                    ForEach(shown) { entry in
                        row(entry)
                    }
                    .onDelete { offsets in
                        let removed = offsets.map { shown[$0].id }
                        Task { await perform { try await app.lists.remove(removed, fromList: list.id) } }
                    }
                } header: {
                    if !entries.isEmpty { stationsHeader }
                }
            }
        }
        .overlay {
            if let errorMessage, entries == nil {
                LoadFailureView(title: "Couldn't Load List", systemImage: "list.star", message: errorMessage) { Task { await load() } }
            } else if entries == nil {
                ProgressView()
            } else if entries?.isEmpty == true {
                ContentUnavailableView("This List Is Empty", systemImage: "antenna.radiowaves.left.and.right", description: Text("Open a station and tap Add to List to add it here."))
            }
        }
        .navigationTitle(current.name)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if current.isPublic {
                    ShareLink(item: app.server.listPage(list.id), subject: Text(current.name))
                }
                Button("Show on Map", systemImage: "map") { showOnMap() }
                if current.isOwner == true, let enabled = current.notificationsEnabled {
                    Button(enabled ? "Turn Off Notifications" : "Turn On Notifications", systemImage: enabled ? "bell.fill" : "bell") {
                        Task { await perform { try await app.lists.setNotifications(!enabled, forList: list.id) } }
                    }
                    .contentTransition(.symbolEffect(.replace))
                }
            }
        }
        .errorAlert($actionError)
        .toast($toast)
        .refreshable { await refresh() }
        .task {
            if !page.hasLoaded || app.lists.needsEntries(of: list.id) { await load() }
        }
    }

    @ViewBuilder
    private func row(_ entry: ListEntry) -> some View {
        switch entry {
        case let .database(station):
            NavigationLink(route: .station(.database(station.id))) {
                StationRowLabel(station: station)
            }
        case let .register(site):
            NavigationLink(route: .station(.register(site.id))) {
                RegisterSiteRowLabel(site: site)
            }
        }
    }

    private var stationsHeader: some View {
        HStack(spacing: 8) {
            Text("Stations")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Menu {
                Picker("Sort", selection: $page.sort.animation()) {
                    ForEach(ListSort.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(page.sort.title)
                    Image(systemName: "chevron.up.chevron.down")
                        .imageScale(.small)
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 28)
                .contentShape(.rect)
            }
            .accessibilityLabel(Text("Sort, \(page.sort.title)"))
            .accessibilityHint("Changes the order of the list.")
        }
        .textCase(nil)
    }

    private func showOnMap() {
        app.showOnMap(.list(current, coordinates: app.lists.knownCoordinates(of: list.id)))
    }

    private func perform(_ action: () async throws -> Void) async {
        do {
            try await action()
        } catch is CancellationError {
            return
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func refresh() async {
        guard entries != nil else { return await load() }
        errorMessage = nil
        await load()
        if let errorMessage { toast = .refreshFailure(errorMessage) }
    }

    private func load() async {
        do {
            try await app.lists.loadEntries(of: list.id)
            page.hasLoaded = true
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
