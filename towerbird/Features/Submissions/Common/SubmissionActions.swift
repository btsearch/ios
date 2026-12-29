import SwiftUI

struct WithdrawSubmissionButton: View {
    let submission: Submission
    @Binding var confirming: Submission?

    var body: some View {
        Button("Delete", systemImage: "trash", role: .destructive) { confirming = submission }
    }
}

struct EditOnWebButton: View {
    let submission: Submission

    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Edit on the Web", systemImage: "safari") { openURL(app.server.submissionEditPage(submission.id)) }
    }
}

struct SubmissionActions: View {
    let submission: Submission
    let editability: SubmissionEditability
    let onEdit: () -> Void
    @Binding var confirmingWithdrawal: Submission?

    var body: some View {
        if editability.offersEditor {
            Button("Edit", systemImage: "pencil", action: onEdit)
                .tint(.accentColor)
        } else if editability == .onWeb {
            EditOnWebButton(submission: submission)
        }
        if submission.isPending {
            WithdrawSubmissionButton(submission: submission, confirming: $confirmingWithdrawal)
        }
    }
}

extension View {
    func submissionWithdrawal(confirming: Binding<Submission?>, withdrawingID: Binding<String?>, onWithdrawn: @escaping (String) -> Void) -> some View {
        modifier(SubmissionWithdrawal(confirming: confirming, withdrawingID: withdrawingID, onWithdrawn: onWithdrawn))
    }
}

private struct SubmissionWithdrawal: ViewModifier {
    @Binding var confirming: Submission?
    @Binding var withdrawingID: String?
    let onWithdrawn: (String) -> Void

    @Environment(AppModel.self) private var app
    @State private var errorMessage: String?

    func body(content: Content) -> some View {
        content
            .pageConfirmation(Text("Delete This Submission?"), presenting: $confirming) { submission in
                Button("Delete", role: .destructive) { Task { await withdraw(submission) } }
            } message: { _ in
                Text("It's deleted for good. You can't undo this.")
            }
            .errorAlert($errorMessage, title: "Couldn't Delete Submission")
    }

    private func withdraw(_ submission: Submission) async {
        guard withdrawingID == nil else { return }
        withdrawingID = submission.id
        defer { withdrawingID = nil }
        do {
            try await app.service.withdrawSubmission(submission.id)
            onWithdrawn(submission.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
