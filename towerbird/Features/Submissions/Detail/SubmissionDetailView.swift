import SwiftUI

struct SubmissionDetailView: View {
    @Bindable var page: SubmissionPage

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @Environment(\.dismiss) private var dismiss
    @State private var submission: Submission
    @State private var live: Station?
    @State private var isLiveResolved = false
    @State private var confirmingWithdrawal: Submission?
    @State private var withdrawingID: String?
    @State private var toast: String?
    @State private var uploadedPhotos: [SubmissionPhoto]?
    @State private var viewerItems: [PhotoViewer.Item] = []
    @State private var viewerIndex: Int?

    init(submission: Submission, page: SubmissionPage) {
        self.page = page
        _submission = State(initialValue: submission)
    }

    private var waitsForStation: Bool {
        submission.comparesWithStation && submission.stationId != nil && !isLiveResolved
    }

    private var comparedStation: Station? {
        submission.comparesWithStation ? live : nil
    }

    private var editability: SubmissionEditability {
        waitsForStation ? .closed : submission.editability(live: comparedStation, catalog: app.catalog)
    }

    var body: some View {
        List {
            Section { stationCard }
            Section { reviewLines }
            if let note = submission.note {
                Section("Your Note") {
                    ExpandableText(Text(note), collapsedLines: 6)
                        .textSelection(.enabled)
                }
            }
            if let note = submission.reviewNote {
                Section("Reviewer's Note") {
                    ExpandableText(Text(note), collapsedLines: 6)
                        .textSelection(.enabled)
                }
            }
            if submission.action == .delete {
                Section("Station Removal") {
                    Label {
                        Text("This submission asks to remove the station. Once approved, the station will be marked as inactive.")
                    } icon: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                }
            } else if waitsForStation {
                Section {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            } else {
                SubmissionChangesSections(diff: SubmissionDiff(submission: submission, live: comparedStation, catalog: app.catalog, units: units, uploadedPhotos: uploadedPhotos), action: submission.action) { items, index in
                    viewerItems = items
                    viewerIndex = index
                }
            }
        }
        .navigationTitle("Submission")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(item: $page.editor) { editor in
            SubmissionEditorView(editor: editor) { [weak page] in page?.didSave() }
        }
        .onChange(of: page.savedCount) {
            Task {
                await reload()
                app.you.onSubmissionEdited()
            }
        }
        .toast($toast)
        .photoViewer(index: $viewerIndex) { viewerItems }
        .refreshable { await reload() }
        .task {
            if !isLiveResolved { await reload() }
        }
    }

    @ViewBuilder
    private var stationCard: some View {
        let card = HStack(spacing: 12) {
            OperatorBadge(brand: app.catalog.brand(forOperatorID: submission.operatorId), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: app.catalog.title(for: submission))
                    .font(.headline)
                if let place = submission.placeLine {
                    Text(place)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 2)
        if let id = submission.station?.id {
            NavigationLink(route: .station(.database(id))) { card }
                .accessibilityHint("Opens the station.")
        } else {
            card
        }
    }

    @ViewBuilder
    private var reviewLines: some View {
        SubmissionMetaLine(submission: submission)
        if let reviewer = submission.reviewer {
            SpacedParts {
                Text("Reviewed by \(reviewer.displayName)")
                if let reviewedAt = submission.reviewedAt {
                    Text(Formatting.relative(reviewedAt))
                        .tooltip(Formatting.fullDateTime(reviewedAt))
                        .accessibilityHint("Shows the exact time.")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if editability.offersEditor {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit Submission", systemImage: "pencil") { page.editor = SubmissionEditor(submissionID: submission.id) }
                    .disabled(withdrawingID != nil)
            }
        }
        if submission.isPending {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis") {
                    if editability == .onWeb {
                        EditOnWebButton(submission: submission)
                    }
                    WithdrawSubmissionButton(submission: submission, confirming: $confirmingWithdrawal)
                }
                .disabled(withdrawingID != nil)
                .submissionWithdrawal(confirming: $confirmingWithdrawal, withdrawingID: $withdrawingID) { id in
                    app.you.onSubmissionWithdrawn(id)
                    dismiss()
                }
            }
        }
    }

    private func reload() async {
        do {
            submission = try await app.service.submission(submission.id)
        } catch is CancellationError {
            return
        } catch {
            showRefreshFailure(error)
        }
        if submission.comparesWithStation, let id = submission.stationId {
            do {
                live = try await app.service.station(id)
            } catch is CancellationError {
                return
            } catch {
                live = nil
                showRefreshFailure(error)
            }
        }
        isLiveResolved = true
        if (submission.changes.photos?.uploadedCount ?? 0) == 0 {
            uploadedPhotos = nil
        } else {
            do {
                uploadedPhotos = try await app.service.submissionPhotos(submission.id)
            } catch is CancellationError {
                return
            } catch {
                showRefreshFailure(error)
            }
        }
        if submission.changes.location?.structure?.ownerId != nil, let code = submission.ownersCountry(live: live, catalog: app.catalog) {
            await app.catalog.ensureStructureOwners(for: code)
        }
    }

    private func showRefreshFailure(_ error: Error) {
        guard !Task.isCancelled else { return }
        toast = .refreshFailure(error.localizedDescription)
    }
}
