import SwiftUI

struct ListedSubmissionView: View {
    let submission: Submission

    @Environment(\.pageStates) private var states
    @State private var holder = PageStateHolder<SubmissionPage>()

    var body: some View {
        SubmissionDetailView(
            submission: submission,
            page: holder.value(for: .submission(submission), in: states) { SubmissionPage() }
        )
    }
}
