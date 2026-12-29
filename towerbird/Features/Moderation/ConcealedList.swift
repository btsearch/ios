import SwiftUI

struct ConcealedList<Item: Identifiable & Sendable, Row: View>: View where Item.ID: Sendable {
    struct Wording {
        let title: LocalizedStringKey
        let systemImage: String
        let footer: LocalizedStringKey
        let failure: LocalizedStringKey
        let empty: LocalizedStringKey
        let emptyHint: LocalizedStringKey
        let signInHint: LocalizedStringKey
        let reveal: LocalizedStringKey
    }

    let wording: Wording
    let fetch: () async throws -> [Item]
    let reveal: (Item) async throws -> Void
    @ViewBuilder let row: (Item) -> Row

    @Environment(AppModel.self) private var app
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var items: LoadState<[Item]> = .loading
    @State private var revealing: Set<Item.ID> = []
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if app.auth.holdsReportingScopes {
                loadedContent
            } else if !app.auth.offersReporting {
                ContentUnavailableView(wording.title, systemImage: wording.systemImage, description: Text("This feature is turned off on \(app.server.host) right now."))
            } else {
                ContentUnavailableView {
                    Label("Sign In Again", systemImage: wording.systemImage)
                } description: {
                    Text(wording.signInHint)
                } actions: {
                    SignInButton("Sign In Again")
                        .glassProminentButtonStyle()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(wording.title)
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert($errorMessage)
        .task(id: app.auth.holdsReportingScopes) {
            if app.auth.holdsReportingScopes { await load() }
        }
    }

    @ViewBuilder
    private var loadedContent: some View {
        switch items {
        case .loading:
            ProgressView()
        case let .failed(message):
            LoadFailureView(title: wording.failure, systemImage: "wifi.exclamationmark", message: message) {
                items = .loading
                Task { await load() }
            }
        case let .loaded(items) where items.isEmpty:
            ContentUnavailableView(wording.empty, systemImage: wording.systemImage, description: Text(wording.emptyHint))
        case let .loaded(items):
            List {
                Section {
                    ForEach(items) { item in
                        if dynamicTypeSize >= .xxLarge {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 12) { row(item) }
                                    .lineLimit(2)
                                revealButton(item)
                            }
                        } else {
                            HStack(spacing: 12) {
                                row(item)
                                    .lineLimit(1)
                                Spacer(minLength: 8)
                                revealButton(item)
                            }
                        }
                    }
                } footer: {
                    Text(wording.footer)
                }
            }
            .refreshable { await load() }
        }
    }

    private func revealButton(_ item: Item) -> some View {
        let isBusy = revealing.contains(item.id)
        return Button { Task { await show(item) } } label: {
            Text(wording.reveal)
                .opacity(isBusy ? 0 : 1)
                .overlay { if isBusy { ProgressView() } }
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .disabled(isBusy)
    }

    private func load() async {
        guard let result = await LoadState<[Item]>.result(of: fetch) else { return }
        if case let .failure(error) = result, items.value != nil { errorMessage = error.localizedDescription }
        items = items.settled(by: result)
    }

    private func show(_ item: Item) async {
        revealing.insert(item.id)
        defer { revealing.remove(item.id) }
        do {
            try await reveal(item)
            withAnimation { items = .loaded((items.value ?? []).filter { $0.id != item.id }) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
