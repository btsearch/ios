import SwiftUI

struct EditStationView: View {
    private let onShowSubmissions: (() -> Void)?
    private let mode: Mode

    @Environment(AppModel.self) var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: EditorSession
    @State private var isConfirmingDiscard = false
    @State var editingCell: CellDraft?
    @State var runningFetch: Fetch?
    @State var identifierOutcome: FetchOutcome?
    @State var azimuthOutcome: FetchOutcome?
    @State var azimuthPreview: AzimuthPreview?
    @State var pendingAzimuths: FetchedAzimuths?
    @State var siblings: [Station]?
    @State private var fetchedStationCount: Int?
    @State private var photoPanel = PhotoPanel()
    @State private var neighboursAttempt = 0
    @State var sameIDStation: Station?
    @State var existingStation: Station?

    private enum Mode {
        case proposal
        case revision(SubmissionEditing)
    }

    enum Fetch {
        case identifiers, azimuths
    }

    enum FetchOutcome {
        case identifiersFetched, identifiersNotFound, identifiersFailed
        case azimuthsNotFound(AzimuthSource)
        case azimuthsFailed(AzimuthSource)

        var message: String {
            switch self {
            case .identifiersFetched: String(localized: "Identifiers copied from the partner's station.")
            case .identifiersNotFound: String(localized: "No identifiers found at the partner's station.")
            case .identifiersFailed: String(localized: "Couldn't fetch the identifiers.")
            case let .azimuthsNotFound(source): source.notFoundMessage
            case let .azimuthsFailed(source): source.failedMessage
            }
        }
    }

    init(session: EditorSession, onShowSubmissions: (() -> Void)?) {
        self.init(session: session, mode: .proposal, onShowSubmissions: onShowSubmissions)
    }

    init(session: EditorSession, editing: SubmissionEditing) {
        self.init(session: session, mode: .revision(editing), onShowSubmissions: nil)
    }

    private init(session: EditorSession, mode: Mode, onShowSubmissions: (() -> Void)?) {
        self.onShowSubmissions = onShowSubmissions
        self.mode = mode
        _session = State(initialValue: session)
    }

    var body: some View {
        let sending = session.sending
        let plan = SendPlan(draft: draft, delivery: delivery, sending: sending, rules: cellRules)
        NavigationStack {
            Form {
                Group {
                    stationSection
                    if !draft.isRemoval {
                        EditLocationSection(draft: draft, stationsAtLocation: stationsAtLocation)
                        EditStructureSection(draft: draft, stationsAtLocation: stationsAtLocation)
                        informationSection
                        azimuthsSection
                        EditCellsSections(draft: draft, editingCell: $editingCell)
                    }
                }
                .disabled(sending.isLocked)
                if showsPhotos {
                    EditPhotosSections(photos: draft.photos, panel: photoPanel, isEditable: !session.isSubmitting)
                }
                noteSection
                    .disabled(sending.isLocked)
            }
            .disabled(session.keeper.isOpening)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    KeptFormBar(keeper: session.keeper) { session.startOver(catalog: app.catalog) }
                    PhotoUndoBar(photos: draft.photos)
                    SubmitBar(plan: plan, draft: draft, sending: sending, isSubmitting: session.isSubmitting, onSend: send)
                        .yieldsToKeyboard()
                }
                .animation(.snappy, value: draft.photos.removal)
                .animation(.snappy, value: session.keeper.showsRestoredNotice)
            }
            .modifier(EditorTitle(title: title, subject: draft.station.map { StationSubject(station: $0, catalog: app.catalog) }))
            .interactiveDismissDisabled(plan.isDirty || session.isSubmitting || session.changedServer || draft.photos.removal != nil)
            .photoPanel(photoPanel, photos: draft.photos)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        if plan.isDirty {
                            isConfirmingDiscard = true
                        } else {
                            close()
                        }
                    }
                    .keyboardShortcut(.cancelAction)
                    .disabled(session.isSubmitting)
                    .confirmationDialog("Discard Changes?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
                        Button("Discard Changes", role: .destructive) {
                            session.discard()
                            dismiss()
                        }
                        Button("Keep Editing", role: .cancel) {}
                    } message: {
                        Text("Your edits haven't been sent.")
                    }
                }
            }
            .sheet(item: $editingCell, onDismiss: presentPendingAzimuthPreview) { cell in
                CellEditor(cell: cell, draft: draft)
                    .editorSheetSize()
            }
            .sheet(item: $existingStation) { station in
                ExistingStationEditor(stationID: station.id)
            }
            .sheet(item: $azimuthPreview) { preview in
                AzimuthPreviewSheet(preview: preview) { ticked in
                    withAnimation { draft.applyAzimuthPreview(preview.lines, ticked: ticked) }
                }
                .editorSheetSize()
            }
            .alert(successTitle, isPresented: $session.didSubmit) {
                if let onShowSubmissions {
                    Button("My Submissions") {
                        onShowSubmissions()
                        close()
                    }
                }
                Button("OK", role: .cancel, action: close)
            } message: {
                successMessage
            }
            .alert(sending.failure?.title ?? "", isPresented: Binding(isPresent: Bindable(sending).failure), presenting: sending.failure) { failure in
                if failure.canRetry {
                    Button("Try Again", action: send)
                    Button("Close", role: .cancel) {}
                } else {
                    Button("OK", role: .cancel) {}
                }
            } message: { failure in
                Text(failure.message)
            }
        }
        .editorSheetSize()
        .task(id: app.auth.accountID) {
            await session.open(auth: app.auth, server: app.server, service: app.service, catalog: app.catalog)
        }
        .onChange(of: draft.snapshot) { session.keeper.draftChanged() }
        .onChange(of: scenePhase) { _, phase in session.keeper.sceneChanged(to: phase) }
        .onDisappear { session.keeper.save() }
        .task(id: siteIDQuery) { await checkSiteID() }
        .task(id: NeighboursQuery(locationID: draft.conventions.allowsHostStations ? draft.hostLocationID : nil, attempt: neighboursAttempt)) {
            await loadNeighbours()
        }
        .task(id: app.catalog.countryCode(of: draft.subject)) {
            guard let code = app.catalog.countryCode(of: draft.subject) else { return }
            async let owners: Void = app.catalog.ensureStructureOwners(for: code)
            async let bandPlans: Void = app.catalog.ensureBandPlans(for: [code])
            _ = await (owners, bandPlans)
        }
        .task {
            guard fetchedStationCount == nil, let id = draft.station?.location?.id else { return }
            fetchedStationCount = try? await app.records.locations.value(for: id).stations?.count
        }
        .task(id: showsPhotos) {
            guard showsPhotos, draft.photos.needsLoading else { return }
            await draft.photos.load(using: app.service)
        }
        .regionLookup(for: draft, service: app.service)
        .onChange(of: app.catalog.editConventions(for: draft.subject)) { _, conventions in
            draft.refreshConventions(conventions)
        }
    }

    var draft: StationDraft { session.draft }

    private var showsPhotos: Bool {
        !draft.isRemoval && app.catalog.settings?.features?.photoUploads == true
    }

    private var delivery: Delivery {
        switch mode {
        case .proposal: .submit
        case let .revision(editing): .save(id: editing.id, patch: draft.submissionPatch(editing))
        }
    }

    var cellRules: CellRules {
        app.catalog.cellRules(for: draft)
    }

    var brand: OperatorBrand {
        app.catalog.brand(forOperatorID: draft.operatorID)
    }

    private func send() {
        session.send(delivery, service: app.service)
    }

    private func close() {
        session.close()
        dismiss()
    }

    private struct NeighboursQuery: Hashable {
        let locationID: Int?
        let attempt: Int
    }

    private func loadNeighbours() async {
        guard draft.conventions.allowsHostStations, let id = draft.hostLocationID else {
            draft.setNeighbours(nil)
            return
        }
        draft.setNeighbours(.loading)
        switch await LoadState<[Station]?>.result(of: { try await app.records.locations.value(for: id).stations }) {
        case nil: return
        case let .success(stations)?: draft.setNeighbours(stations.map { .loaded($0) })
        case let .failure(error)?: draft.setNeighbours(.failed(error.localizedDescription))
        }
    }

    private var title: LocalizedStringKey {
        switch mode {
        case .proposal: draft.isNewStation ? "New Station" : "Edit Station"
        case .revision: "Edit Submission"
        }
    }

    private var successTitle: Text {
        switch mode {
        case .proposal: draft.isRemoval ? Text("Removal Proposed") : Text("Submission Sent")
        case .revision: Text("Submission Updated")
        }
    }

    private var successMessage: Text {
        switch mode {
        case .proposal:
            draft.isRemoval
                ? Text("You'll get a notification when an editor reviews it.")
                : Text("You'll get a notification when an editor reviews it. Until then you can still edit it.")
        case .revision:
            Text("An editor will review the updated version.")
        }
    }

    private var stationSection: some View {
        Section {
            if let station = draft.station {
                stationIdentity(station)
            }
            switch mode {
            case .revision:
                LabeledContent("Submission type", value: draft.action.title)
            case .proposal where draft.isNewStation:
                EmptyView()
            case .proposal:
                VStack(alignment: .leading, spacing: 10) {
                    Text("Submission type")
                        .font(.subheadline.weight(.semibold))
                    Picker("Submission type", selection: Binding(get: { draft.action }, set: { action in withAnimation { draft.setAction(action) } })) {
                        ForEach([Submission.Action.update, .delete], id: \.self) { action in
                            Text(action.title).tag(action)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                .padding(.vertical, 4)
            }
            if !draft.isRemoval {
                operatorPicker
                if draft.conventions.allowsHostStations, !draft.isNewStation || draft.hostLocationID != nil {
                    hostPicker
                }
            }
        } header: {
            Text("Station")
        } footer: {
            if draft.isRemoval {
                Text("Say in the note why this station should be removed.")
            } else if draft.conventions.allowsHostStations {
                hostFooter
            }
        }
    }

    private func stationIdentity(_ station: Station) -> some View {
        HStack(spacing: 12) {
            OperatorBadge(brand: brand, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(verbatim: draft.subject.changesOperator ? app.catalog.operatorName(draft.operatorID) : app.catalog.operatorName(for: station))
                    Text(verbatim: station.displayID)
                        .monospaced()
                }
                .font(.headline)
                if let address = station.location?.addressTitle {
                    Text(address)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let technologies = app.catalog.technologySummary(of: station, nameFont: .subheadline.weight(.semibold)) {
                    Text(technologies)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var hostFooter: some View {
        if case .failed = draft.neighbours {
            HStack(alignment: .firstTextBaseline) {
                Text("Couldn't load the stations at this location.")
                Spacer(minLength: 8)
                Button("Try Again") { neighboursAttempt += 1 }
                    .font(.footnote.weight(.semibold))
            }
        } else if draft.hostsOthers {
            Text("Other stations run on this station's hardware.")
        }
    }

    private var stationsAtLocation: Int {
        fetchedStationCount ?? draft.station?.location.flatMap { app.records.locations.cachedValue(for: $0.id)?.stations?.count } ?? 0
    }

    private var noteSection: some View {
        let placeholder: LocalizedStringKey = draft.isRemoval ? "Why should this station be removed?" : "Optional"
        return Section {
            TextField(placeholder, text: Binding(get: { draft.reviewerNote }, set: { draft.setReviewerNote($0) }), axis: .vertical)
                .lineLimit(3...8)
        } header: {
            Text("Note for the editor")
        } footer: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Say where the information comes from. Editors review every change before it appears.")
                Spacer(minLength: 0)
                LengthCounter(text: draft.reviewerNote, limit: StationDraft.reviewerNoteMaxLength)
            }
        }
    }
}

private struct EditorTitle: ViewModifier {
    let title: LocalizedStringKey
    let subject: StationSubject?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let subject {
            content.stationSubpageTitle(title, subject: subject)
        } else {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
