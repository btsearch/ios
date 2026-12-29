import SwiftUI

struct NewListSheet: View {
    var initialTarget: StationTarget?

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var isPublic = false
    @State private var notifications = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .submitLabel(.done)
                        .onChange(of: name) { _, typed in name = typed.limited(toUTF16: ListsStore.maxNameLength) }
                }
                Section {
                    Toggle("Public", isOn: $isPublic)
                    Toggle("Notify me about changes", isOn: $notifications)
                } footer: {
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(.red)
                    } else {
                        Text("Anyone with the link can see a public list.")
                    }
                }
            }
            .navigationTitle("New List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Create", systemImage: "checkmark") { Task { await create() } }
                            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func create() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await app.lists.create(name: name, isPublic: isPublic, notifications: notifications, containing: initialTarget)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
