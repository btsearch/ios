import SwiftUI

struct ReportSheet: View {
    let subject: ReportSubject
    let onBlock: (UserRef) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ReportDraft()
    @State private var isSending = false
    @State private var isSent = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if isSent {
                ReportSentView(subject: subject, onBlock: onBlock) { dismiss() }
            } else {
                form
            }
        }
        .presentationDetents([isSent ? .medium : .large])
        .interactiveDismissDisabled(isSending)
    }

    private var form: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Reason", selection: $draft.reason) {
                        ForEach(ReportReason.allCases) { reason in
                            Text(reason.title).tag(ReportReason?.some(reason))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("Reason")
                } footer: {
                    Text("Only moderators will see your report.")
                }
                Section {
                    TextField(subject.target.notePrompt, text: $draft.note, axis: .vertical)
                        .lineLimit(3...8)
                        .onChange(of: draft.note) { _, typed in draft.note = typed.limited(toUTF16: ReportDraft.maxNoteLength) }
                } header: {
                    if draft.isNoteRequired {
                        Text(LocalizedStringResource("report-note", defaultValue: "Details", comment: "Heading of the text field in the report form"))
                    } else {
                        Text(LocalizedStringResource("report-note-optional", defaultValue: "Details (optional)", comment: "Heading of the text field in the report form"))
                    }
                } footer: {
                    HStack(alignment: .firstTextBaseline) {
                        if let errorMessage {
                            Text(errorMessage)
                                .foregroundStyle(.red)
                        }
                        Spacer(minLength: 8)
                        LengthCounter(text: draft.note, limit: ReportDraft.maxNoteLength)
                    }
                }
            }
            .disabled(isSending)
            .navigationTitle(subject.target.reportTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .disabled(isSending)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSending {
                        ProgressView()
                    } else {
                        Button("Submit", systemImage: "checkmark") { Task { await send() } }
                            .disabled(!draft.canSend)
                    }
                }
            }
        }
    }

    private func send() async {
        guard let reason = draft.reason, draft.canSend else { return }
        isSending = true
        defer { isSending = false }
        errorMessage = nil
        do {
            try await app.moderation.report(subject.target, reason: reason, note: draft.trimmedNote)
            withAnimation { isSent = true }
            AccessibilityNotification.ScreenChanged().post()
        } catch {
            errorMessage = error.localizedDescription
            AccessibilityNotification.Announcement(error.localizedDescription).post()
        }
    }
}

private struct ReportSentView: View {
    let subject: ReportSubject
    let onBlock: (UserRef) -> Void
    let onDone: () -> Void

    private var blockable: UserRef? {
        if case .comment = subject.target { subject.author } else { nil }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                    .padding(.bottom, 6)
                Text("Thanks, we'll look into it")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                message
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.top, 40)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button(action: onDone) {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .glassProminentButtonStyle()
                if let blockable {
                    Button(role: .destructive) { onBlock(blockable) } label: {
                        Text("Block User").frame(maxWidth: .infinity)
                    }
                    .glassButtonStyle()
                    .tint(.red)
                }
            }
            .controlSize(.large)
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    private var message: Text {
        switch subject.target {
        case .comment:
            if let blockable {
                Text("You won't see this comment anymore. You can also block \(blockable.handle) to hide this account's other comments.")
            } else {
                Text("You won't see this comment anymore.")
            }
        case .photo: Text("Our moderators will check the photo.")
        case .user: Text("Our moderators will check the profile.")
        }
    }
}

private extension ReportTarget {
    var reportTitle: LocalizedStringKey {
        switch self {
        case .comment: "Report Comment"
        case .photo: "Report Photo"
        case .user: "Report Profile"
        }
    }

    var notePrompt: LocalizedStringKey {
        switch self {
        case .comment: "What's wrong with this comment?"
        case .photo: "What's wrong with this photo?"
        case .user: "What's wrong with this profile?"
        }
    }
}

private extension ReportReason {
    var title: LocalizedStringKey {
        switch self {
        case .spam: "Spam or advertising"
        case .harassment: "Insults or harassment"
        case .hate: "Hate speech"
        case .explicit: "Nudity or violence"
        case .illegal: "Illegal content"
        case .privacy: "Personal data or someone's likeness"
        case .other: "Something else"
        }
    }
}
