import SwiftUI

struct MySubmissionsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.pageStates) private var states
    @State private var holder = PageStateHolder<SubmissionListPage>()

    var body: some View {
        SubmissionList(filterKey: SubmissionFilter.storageKey(on: app.server), page: holder.value(for: .you(.submissions), in: states) { SubmissionListPage() })
    }
}

private struct SubmissionList: View {
    @Bindable var page: SubmissionListPage

    @Environment(AppModel.self) private var app
    @AppStorage private var filter: SubmissionFilter
    @State private var searchText = ""
    @State private var query = ""
    @State private var pager = CursorPager<Submission>()
    @State private var loadedKey: LoadKey?
    @State private var confirmingWithdrawal: Submission?
    @State private var withdrawingID: String?
    @State private var toast: String?

    private struct LoadKey: Hashable {
        let filter: SubmissionFilter
        let query: String
        let revision: Int
    }

    private static let queryLimit = 100

    init(filterKey: String, page: SubmissionListPage) {
        self.page = page
        _filter = AppStorage(wrappedValue: SubmissionFilter(), filterKey)
    }

    private var currentKey: LoadKey { LoadKey(filter: filter, query: query, revision: app.you.submissionsRevision) }
    private var isFiltered: Bool { filter.activeCount > 0 || !query.isEmpty }
    private var canCreate: Bool { app.auth.isSignedIn && app.offers(.submissions) && app.catalog.acceptsNewStations }

    var body: some View {
        List {
            ForEach(pager.items ?? []) { submission in
                NavigationLink(route: .submission(submission)) {
                    SubmissionRow(submission: submission)
                }
                .disabled(withdrawingID == submission.id)
                .opacity(withdrawingID == submission.id ? 0.5 : 1)
                .contextMenu {
                    actions(for: submission)
                }
                .swipeActions(edge: .trailing) {
                    actions(for: submission)
                }
            }
            PagingFooter(pager, failure: "Couldn't load more submissions.")
        }
        .listStyle(.plain)
        .overlay { emptyState }
        .navigationTitle("My Submissions")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: Text("Search by station ID or submission ID"))
        .toolbar {
            if app.auth.isSignedIn {
                ToolbarItem(placement: .topBarTrailing) {
                    SubmissionFiltersMenu(filter: $filter)
                }
            }
            if canCreate {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New Station", systemImage: "plus") { page.newStation = NewStationEditor() }
                }
            }
        }
        .onAppear {
            app.you.onSubmissionWithdrawn = withdrawn
            app.you.onSubmissionEdited = { Task { await load(currentKey) } }
        }
        .sheet(item: $page.newStation) { editor in
            NewStationEditorView(start: .blank, editor: editor) { [you = app.you] in you.onSubmissionEdited() }
        }
        .sheet(item: $page.editor) { editor in
            SubmissionEditorView(editor: editor) { [you = app.you] in you.onSubmissionEdited() }
        }
        .submissionWithdrawal(confirming: $confirmingWithdrawal, withdrawingID: $withdrawingID, onWithdrawn: withdrawn)
        .toast($toast)
        .refreshable { await refresh() }
        .task(id: searchText) {
            let trimmed = String(searchText.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.queryLimit))
            guard trimmed != query else { return }
            if !trimmed.isEmpty {
                try? await Task.sleep(for: InputPause.typing)
                guard !Task.isCancelled else { return }
            }
            query = trimmed
        }
        .task(id: app.auth.isSignedIn ? currentKey : nil) {
            guard app.auth.isSignedIn else {
                pager.reset()
                loadedKey = nil
                return
            }
            guard currentKey != loadedKey else { return }
            pager.reset()
            await load(currentKey)
        }
    }

    private func actions(for submission: Submission) -> some View {
        SubmissionActions(
            submission: submission,
            editability: editability(of: submission),
            onEdit: { page.editor = SubmissionEditor(submissionID: submission.id) },
            confirmingWithdrawal: $confirmingWithdrawal
        )
    }

    private func editability(of submission: Submission) -> SubmissionEditability {
        submission.editability(live: nil, catalog: app.catalog)
    }

    @ViewBuilder
    private var emptyState: some View {
        if !app.auth.isSignedIn {
            ContentUnavailableView {
                Label("My Submissions", systemImage: "square.and.pencil")
            } description: {
                Text("Sign in with \(app.server.host) to see your submissions and their status.")
            } actions: {
                SignInButton()
                    .glassProminentButtonStyle()
            }
        } else {
            switch pager.state {
            case let .failed(message):
                ContentUnavailableView {
                    Label("Couldn't Load Submissions", systemImage: "square.and.pencil")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") { Task { await load(currentKey) } }
                }
            case .loading:
                ProgressView()
            case let .loaded(items) where items.isEmpty && isFiltered:
                ContentUnavailableView {
                    Label("No Results", systemImage: "magnifyingglass")
                } description: {
                    Text("No submissions match the filters.")
                } actions: {
                    Button("Clear Filters") {
                        filter = SubmissionFilter()
                        searchText = ""
                    }
                }
            case let .loaded(items) where items.isEmpty:
                ContentUnavailableView {
                    Label("No Submissions Yet", systemImage: "square.and.pencil")
                } description: {
                    Text("Changes you suggest show up here with the editors' decisions.")
                } actions: {
                    if canCreate {
                        Button("New Station") { page.newStation = NewStationEditor() }
                    }
                }
            case .loaded:
                EmptyView()
            }
        }
    }

    private func load(_ key: LoadKey) async {
        let service = app.service
        await pager.load { cursor in
            try await service.submissions(
                status: key.filter.status,
                countryCodes: key.filter.countryCodes,
                operatorIDs: key.filter.operatorIDs,
                query: key.query,
                cursor: cursor
            )
        }
        guard !Task.isCancelled, key == currentKey, pager.items != nil, pager.errorMessage == nil else { return }
        loadedKey = key
    }

    private func refresh() async {
        let hadRows = pager.items != nil
        await load(currentKey)
        if hadRows, let errorMessage = pager.errorMessage {
            toast = .refreshFailure(errorMessage)
        }
    }

    private func withdrawn(_ id: String) {
        withAnimation { pager.remove(id) }
        toast = String(localized: "Submission deleted")
    }
}
