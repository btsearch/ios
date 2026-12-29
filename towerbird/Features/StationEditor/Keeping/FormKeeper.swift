import Observation
import SwiftUI

@MainActor
@Observable
final class FormKeeper {
    enum Phase {
        case waiting, opening, keeping, ended
    }

    enum SentState {
        case waiting, gone, unsent, unknown

        static func after(_ error: Error) -> SentState {
            switch error as? APIError {
            case let .http(status, _, _)? where status == 404: .unsent
            case .transport?: .waiting
            default: .unknown
            }
        }
    }

    let slot: KeptFormSlot
    private(set) var phase = Phase.waiting
    private(set) var showsRestoredNotice = false
    @ObservationIgnored private let draft: StationDraft
    @ObservationIgnored private let sending: SubmissionSending
    @ObservationIgnored private var account: String?
    @ObservationIgnored private var attempt = 0
    @ObservationIgnored private var key: FormKey?
    @ObservationIgnored private var claim: FormClaim?
    @ObservationIgnored private var lastQueued: KeptForm?
    @ObservationIgnored private var stored: KeptForm?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var pendingSince: Date?
    @ObservationIgnored private var heldPhotoFiles: Set<String> = []
    @ObservationIgnored private var followsAuth = false
    @ObservationIgnored private let quietTime: Duration

    private static let longestWait: TimeInterval = 10

    init(_ slot: KeptFormSlot, draft: StationDraft, sending: SubmissionSending, quietTime: Duration = .seconds(1)) {
        self.slot = slot
        self.draft = draft
        self.sending = sending
        self.quietTime = quietTime
    }

    var isOpening: Bool { phase == .opening }

    func follow(_ auth: AuthManager) {
        guard !followsAuth else { return }
        followsAuth = true
        auth.observeAccount { [weak self, weak auth] _ in self?.accountChanged(to: auth?.accountID) }
    }

    func open(account: String?, server: Server, service: TowerbirdService, catalog: Catalog) async {
        accountChanged(to: account)
        guard let account, phase == .waiting else { return }
        attempt &+= 1
        let attempt = attempt
        phase = .opening
        self.account = account
        let key = FormKey(server: server, account: account, form: slot.name)
        guard let claim = await FormClaims.claim(key) else {
            if isStillOpening(attempt) { phase = .ended }
            return
        }
        guard isStillOpening(attempt) else { return }
        self.claim = claim
        self.key = key
        let read = await withCheckedContinuation { continuation in EditFormStore.read(key) { continuation.resume(returning: $0) } }
        guard isStillOpening(attempt) else { return }
        guard let kept = read.flatMap(KeptForm.decode), kept.origin == slot.origin else { return start() }
        stored = kept
        lastQueued = kept
        guard !draft.isTouched else { return start() }

        var resumedSend: KeptSent?
        if let sent = kept.sent {
            let state = await sentState(sent.submissionID, service: service)
            guard isStillOpening(attempt) else { return }
            guard !Task.isCancelled else { return stopOpening() }
            switch state {
            case .gone:
                return start()
            case .unsent:
                break
            case .waiting, .unknown:
                guard !Set(kept.edited.photos.added.map(\.id)).isSubset(of: sent.arrived) else { return start() }
                resumedSend = sent
            }
        }
        draft.restore(kept.edited, over: kept.base, catalog: catalog)
        sending.restoreSendKeys(kept.sendKeys)
        if let resumedSend {
            draft.photos.resumeSent(submissionID: resumedSend.submissionID, arrived: Set(resumedSend.arrived))
            sending.resume(submissionID: resumedSend.submissionID)
        }
        start()
        if resumedSend != nil {
            await draft.photos.loadUploaded(using: service)
        } else if kept.edited != kept.base {
            showsRestoredNotice = true
        }
    }

    private func sentState(_ id: String, service: TowerbirdService) async -> SentState {
        do {
            return try await service.submission(id).status == .pending ? .waiting : .gone
        } catch {
            return .after(error)
        }
    }

    private func accountChanged(to account: String?) {
        if account != self.account, phase == .opening || phase == .keeping { letGo() }
    }

    private func isStillOpening(_ attempt: Int) -> Bool {
        phase == .opening && attempt == self.attempt
    }

    private func letGo() {
        attempt &+= 1
        saveTask?.cancel()
        saveTask = nil
        pendingSince = nil
        heldPhotoFiles.formUnion(keptPhotoFiles)
        claim = nil
        key = nil
        account = nil
        lastQueued = nil
        stored = nil
        showsRestoredNotice = false
        phase = .waiting
    }

    private var keptPhotoFiles: Set<String> {
        (lastQueued?.photoFiles ?? []).union(stored?.photoFiles ?? [])
    }

    private func stopOpening() {
        claim = nil
        key = nil
        phase = .waiting
    }

    private func start() {
        guard phase == .opening else { return }
        phase = .keeping
        save()
    }

    func draftChanged() {
        guard phase == .keeping else { return }
        let now = Date.now
        if pendingSince == nil { pendingSince = now }
        if let pendingSince, now.timeIntervalSince(pendingSince) >= Self.longestWait {
            save()
            return
        }
        saveTask?.cancel()
        let quietTime = quietTime
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: quietTime)
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    func sceneChanged(to phase: ScenePhase) {
        if phase == .background {
            saveBlocking()
        } else if phase != .active {
            save()
        }
    }

    func save() {
        guard let next = nextWrite() else { return }
        let form = next.form
        EditFormStore.write(next.key, next.data) { [weak self] didWrite in
            guard didWrite else { return }
            Task { @MainActor in
                guard let self, self.lastQueued == form else { return }
                self.stored = form
            }
        }
    }

    func saveAndWait() async {
        guard let next = nextWrite() else { return }
        let didWrite = await withCheckedContinuation { continuation in EditFormStore.write(next.key, next.data) { continuation.resume(returning: $0) } }
        if didWrite, lastQueued == next.form { stored = next.form }
    }

    func saveBlocking() {
        guard let next = nextWrite(blocking: true) else { return }
        if EditFormStore.writeImmediately(next.key, next.data) { stored = next.form }
    }

    private func nextWrite(blocking: Bool = false) -> (key: FormKey, form: KeptForm, data: Data)? {
        saveTask?.cancel()
        saveTask = nil
        pendingSince = nil
        guard phase == .keeping, let key else { return nil }
        let form = KeptForm(base: draft.opened, edited: draft.snapshot, sent: sending.keptSent, sendKeys: sending.unansweredKeys, origin: slot.origin)
        if form.isEmpty {
            if lastQueued != nil || stored != nil {
                if blocking {
                    EditFormStore.deleteImmediately(key)
                } else {
                    EditFormStore.delete(key)
                }
            }
            lastQueued = nil
            stored = nil
            return nil
        }
        guard form != lastQueued || form != stored, let data = try? JSONEncoder().encode(form) else { return nil }
        lastQueued = form
        return (key, form, data)
    }

    func startOver(catalog: Catalog) {
        draft.restore(draft.opened, over: draft.snapshot, catalog: catalog)
        hideRestoredNotice()
        save()
    }

    func hideRestoredNotice() {
        showsRestoredNotice = false
    }

    func end() {
        saveTask?.cancel()
        if let key { EditFormStore.delete(key) }
        claim = nil
        lastQueued = nil
        stored = nil
        phase = .ended
    }

    func close() {
        if phase == .keeping { save() }
        claim = nil
        phase = .ended
        draft.photos.clearFiles(except: keptPhotoFiles.union(heldPhotoFiles))
    }
}
