import Observation

@MainActor
@Observable
final class EditorSession: Identifiable {
    let draft: StationDraft
    let sending: SubmissionSending
    let keeper: FormKeeper
    private(set) var isSubmitting = false
    var didSubmit = false
    @ObservationIgnored private let onSubmitted: () -> Void
    @ObservationIgnored private var didNotify = false

    init(draft: StationDraft, slot: KeptFormSlot, onSubmitted: @escaping () -> Void) {
        let sending = SubmissionSending()
        self.draft = draft
        self.sending = sending
        keeper = FormKeeper(slot, draft: draft, sending: sending)
        self.onSubmitted = onSubmitted
    }

    convenience init(station: Station, catalog: Catalog, onSubmitted: @escaping () -> Void) {
        self.init(draft: StationDraft(station: station, catalog: catalog), slot: .station(station.id), onSubmitted: onSubmitted)
    }

    var changedServer: Bool {
        sending.changedServer || draft.photos.deletedUploads
    }

    func open(auth: AuthManager, server: Server, service: TowerbirdService, catalog: Catalog) async {
        keeper.follow(auth)
        await keeper.open(account: auth.accountID, server: server, service: service, catalog: catalog)
    }

    func send(_ delivery: Delivery, service: TowerbirdService) {
        guard !isSubmitting else { return }
        draft.photos.finishRemoval()
        keeper.hideRestoredNotice()
        isSubmitting = true
        let background = BackgroundTime()
        background.begin { [keeper] in keeper.saveBlocking() }
        Task {
            defer {
                isSubmitting = false
                background.end()
            }
            if await sending.send(delivery, draft: draft, service: service, beforeSending: keeper.saveAndWait) {
                keeper.end()
                didSubmit = true
            } else {
                keeper.save()
            }
        }
    }

    func startOver(catalog: Catalog) {
        guard !isSubmitting, !sending.isLocked else { return }
        keeper.startOver(catalog: catalog)
    }

    func close() {
        keeper.close()
        guard changedServer, !didNotify else { return }
        didNotify = true
        onSubmitted()
    }

    func discard() {
        keeper.end()
        close()
    }
}
