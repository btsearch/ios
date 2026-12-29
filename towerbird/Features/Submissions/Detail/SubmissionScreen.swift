import SwiftUI

struct SubmissionScreen: View {
    let id: String

    @Environment(\.pageStates) private var states
    @State private var holder = PageStateHolder<SubmissionPage>()

    var body: some View {
        SubmissionLoader(id: id, page: holder.value(for: .you(.submission(id: id)), in: states) { SubmissionPage() })
    }
}

private struct SubmissionLoader: View {
    let id: String
    let page: SubmissionPage

    @Environment(AppModel.self) private var app

    var body: some View {
        if case let .loaded(submission) = page.submission {
            SubmissionDetailView(submission: submission, page: page)
        } else {
            placeholder
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Submission")
                .navigationBarTitleDisplayMode(.inline)
                .task { await load() }
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        if case let .failed(message) = page.submission {
            LoadFailureView(title: "Couldn't Load Submission", systemImage: "square.and.pencil", message: message) { Task { await load() } }
        } else {
            ProgressView()
        }
    }

    private func load() async {
        page.submission = page.submission.retrying
        guard let result = await LoadState<Submission>.result(of: { try await app.service.submission(id) }) else { return }
        page.submission = page.submission.settled(by: result)
    }
}
