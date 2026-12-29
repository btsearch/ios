import SwiftUI

struct AddToListSheet: View {
    let target: StationTarget

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var busy: Set<String> = []
    @State private var isCreating = false
    @State private var errorMessage: String?

    private var lists: [UserList]? {
        guard app.lists.hasMembership(of: target) else { return nil }
        return app.lists.all
    }

    var body: some View {
        NavigationStack {
            List {
                if let lists {
                    Section {
                        ForEach(lists) { list in
                            Button {
                                Task { await toggle(list) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(verbatim: list.name)
                                        Text("\(list.stationCount) stations")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if busy.contains(list.id) {
                                        ProgressView()
                                    } else if app.lists.contains(target, inList: list.id) {
                                        Image(systemName: "checkmark")
                                            .fontWeight(.semibold)
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                // `.primary` in a list button resolves to the tint
                                .foregroundStyle(Color.primary)
                            }
                            .disabled(busy.contains(list.id))
                        }
                        if app.offers(.lists), app.lists.canCreate {
                            Button("New List", systemImage: "plus") { isCreating = true }
                        }
                    } footer: {
                        if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
                    }
                } else if errorMessage == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
            }
            .overlay {
                if lists == nil, let errorMessage {
                    ListsLoadFailure(message: errorMessage) { Task { await retry() } }
                }
            }
            .navigationTitle("Add to List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .task { await load { try await app.lists.loadMembership(of: target) } }
            .task(id: app.lists.revision) { await load { try await app.lists.loadLists() } }
            .sheet(isPresented: $isCreating) {
                NewListSheet(initialTarget: target)
            }
        }
    }

    private func load(_ loading: () async throws -> Void) async {
        do {
            try await loading()
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func retry() async {
        errorMessage = nil
        await load { try await app.lists.loadMembership(of: target) }
        if app.lists.all == nil { await load { try await app.lists.loadLists() } }
    }

    private func toggle(_ list: UserList) async {
        busy.insert(list.id)
        defer { busy.remove(list.id) }
        do {
            try await app.lists.setListed(!app.lists.contains(target, inList: list.id), for: target, inList: list.id)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
