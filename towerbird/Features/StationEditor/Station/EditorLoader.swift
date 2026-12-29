import SwiftUI

struct EditorLoader<Value, Content: View>: View {
    let title: LocalizedStringKey
    let failureTitle: LocalizedStringKey
    let failureImage: String
    let load: () async throws -> Value
    @ViewBuilder let content: (Value) -> Content

    @State private var state = LoadState<Value>.loading

    var body: some View {
        Group {
            if case let .loaded(value) = state {
                content(value)
            } else {
                EditorPlaceholder(title: title) {
                    if case let .failed(message) = state {
                        LoadFailureView(title: failureTitle, systemImage: failureImage, message: message) { Task { await run() } }
                    } else {
                        ProgressView()
                    }
                }
            }
        }
        .task {
            guard state.isLoading else { return }
            await run()
        }
    }

    private func run() async {
        state = .loading
        guard let result = await LoadState<Value>.result(of: load) else { return }
        state = state.settled(by: result)
    }
}

struct EditorLoadFailure: LocalizedError {
    let errorDescription: String?

    init(_ message: String) {
        errorDescription = message
    }
}

struct EditorPlaceholder<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel", systemImage: "xmark") { dismiss() }
                            .keyboardShortcut(.cancelAction)
                    }
                }
        }
        .editorSheetSize()
    }
}
