import SwiftUI

@MainActor
final class SubmissionEditor: Identifiable {
    fileprivate enum Prepared {
        case editor(EditorSession, SubmissionEditing)
        case webOnly(URL)
    }

    let submissionID: String
    fileprivate var prepared: Prepared?

    init(submissionID: String) {
        self.submissionID = submissionID
    }
}

struct SubmissionEditorView: View {
    let editor: SubmissionEditor
    let onSaved: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private static let regionWait: Duration = .seconds(5)

    var body: some View {
        EditorLoader(title: "Edit Submission", failureTitle: "Couldn't Load Submission", failureImage: "square.and.pencil", load: load) { prepared in
            switch prepared {
            case let .editor(session, editing):
                EditStationView(session: session, editing: editing)
            case let .webOnly(url):
                EditorPlaceholder(title: "Edit Submission") {
                    ContentUnavailableView {
                        Label("Edit This Submission on the Web", systemImage: "safari")
                    } description: {
                        Text("It holds changes the app can't edit yet.")
                    } actions: {
                        Button("Edit on the Web") {
                            openURL(url)
                            dismiss()
                        }
                        .glassProminentButtonStyle()
                    }
                }
            }
        }
    }

    private func load() async throws -> SubmissionEditor.Prepared {
        if let prepared = editor.prepared { return prepared }
        let prepared = try await prepare()
        editor.prepared = prepared
        return prepared
    }

    private func prepare() async throws -> SubmissionEditor.Prepared {
        async let lookups = app.catalog.loadEditLookups()
        let submission = try await app.service.submission(editor.submissionID)
        let hasLookups = await lookups
        guard submission.isPending else {
            throw EditorLoadFailure(String(localized: "This submission has been reviewed and can no longer be edited."))
        }
        let live: Station?
        if submission.action != .create, let stationID = submission.stationId {
            live = try await app.service.station(stationID)
        } else {
            live = nil
        }
        guard hasLookups else {
            throw EditorLoadFailure(String(localized: "Couldn't load the lists of operators and bands. Check your connection and try again."))
        }
        guard submission.editability(live: live, catalog: app.catalog) == .inApp else {
            return .webOnly(app.server.submissionEditPage(submission.id))
        }
        async let owners = proposedOwnerList(for: submission, live: live)
        async let answer = regionAnswer(for: submission, live: live)
        let (ownerList, regionAnswer) = await (owners, answer)
        let reopened = StationDraft.reopening(submission, live: live, catalog: app.catalog, regionAnswer: regionAnswer, owners: ownerList)
        let session = EditorSession(draft: reopened.draft, slot: .submission(reopened.editing.id), onSubmitted: onSaved)
        return .editor(session, reopened.editing)
    }

    private func proposedOwnerList(for submission: Submission, live: Station?) async -> [StructureOwner]? {
        guard submission.changes.location?.structure?.ownerName != nil, let code = submission.ownersCountry(live: live, catalog: app.catalog) else { return nil }
        await app.catalog.ensureStructureOwners(for: code)
        return app.catalog.structureOwners[code]
    }

    private func regionAnswer(for submission: Submission, live: Station?) async -> RegionAnswer {
        guard live == nil, let point = submission.changes.location?.point else { return .unknown }
        let service = app.service
        let lookup = Task { () -> RegionAnswer in
            do {
                return .found(try await service.region(at: point))
            } catch {
                return .unknown
            }
        }
        defer { lookup.cancel() }
        return await withTaskCancellationHandler {
            await lookup.value(waitingAtMost: Self.regionWait) ?? .unknown
        } onCancel: {
            lookup.cancel()
        }
    }
}
