import SwiftUI

struct SubmitBar: View {
    let plan: SendPlan
    let draft: StationDraft
    let sending: SubmissionSending
    let isSubmitting: Bool
    let onSend: () -> Void

    @State private var isConfirmingRemoval = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    if let progress = sending.progress {
                        Text("Uploading photo \(progress.current) / \(progress.total)")
                    } else if draft.isRemoval {
                        Text("Removal proposal")
                    } else if draft.isNewStation {
                        Text(Submission.Action.create.title)
                    } else if plan.changeCount == 0 {
                        Text("No changes to send")
                    } else {
                        Text("\(plan.changeCount) changes to send")
                    }
                }
                .font(.subheadline.weight(.semibold))
                Group {
                    if let progress = sending.progress {
                        ProgressView(value: Double(progress.current - 1), total: Double(progress.total))
                            .accessibilityHidden(true)
                    } else if sending.isLocked {
                        Text("Your other changes were sent. You can only change photos now.")
                            .foregroundStyle(.secondary)
                    } else if let issue = plan.issue, let message = issue.message {
                        Text(message)
                            .foregroundStyle(issue.isToDo ? Color.secondary : Color.red)
                    } else {
                        Text("An editor reviews every submission")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.footnote)
                .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            sendButton
        }
        .padding(.leading, 18)
        .padding(.trailing, 10)
        .padding(.vertical, 10)
        .glassBackground(in: .rect(cornerRadius: 28, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var sendButton: some View {
        if sending.isLocked {
            button(Text("Try Again"), systemImage: "arrow.clockwise", action: onSend)
        } else {
            switch plan.delivery {
            case .submit where draft.isRemoval:
                button(Text("Propose Removal"), systemImage: "trash") { isConfirmingRemoval = true }
                    .tint(.red)
                    .confirmationDialog("Propose Removing This Station?", isPresented: $isConfirmingRemoval, titleVisibility: .visible) {
                        Button("Propose Removal", role: .destructive, action: onSend)
                    } message: {
                        Text("An editor reviews this before anything is removed.")
                    }
            case .submit:
                button(Text("Submit"), systemImage: "paperplane.fill", action: onSend)
            case .save:
                button(Text("Save"), systemImage: "checkmark", action: onSend)
            }
        }
    }

    private func button(_ title: Text, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if isSubmitting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: systemImage)
                }
                title
            }
            .font(.body.weight(.semibold))
        }
        .glassProminentButtonStyle()
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .keyboardShortcut(.return, modifiers: .command)
        .disabled(!plan.canSend || isSubmitting)
    }
}
