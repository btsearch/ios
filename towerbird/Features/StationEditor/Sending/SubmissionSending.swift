import Foundation
import Observation

enum Delivery {
    case submit
    case save(id: String, patch: SubmissionPatch)

    static var submitFailureTitle: String { String(localized: "Couldn't Submit") }
    static var saveFailureTitle: String { String(localized: "Couldn't Save Changes") }

    var failureTitle: String {
        switch self {
        case .submit: Self.submitFailureTitle
        case .save: Self.saveFailureTitle
        }
    }
}

struct KeptSent: Codable, Equatable {
    let submissionID: String
    var arrived: [UUID]
}

@MainActor
@Observable
final class SubmissionSending {
    typealias BeforeSending = @MainActor () async -> Void

    struct Progress: Equatable {
        let current: Int
        let total: Int
    }

    struct Failure: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let canRetry: Bool
    }

    struct Retry {
        let submissionID: String
        var mayHaveStrays: Bool
    }

    private(set) var progress: Progress?
    private(set) var retry: Retry?
    private(set) var changedServer = false
    var failure: Failure?
    @ObservationIgnored private var sendKeys = SubmissionSendKeys()
    @ObservationIgnored private var uploadingTo: String?
    @ObservationIgnored private var arrived: [UUID] = []

    var isLocked: Bool { retry != nil }

    var mayHaveStrays: Bool { retry?.mayHaveStrays == true }

    var keptSent: KeptSent? {
        guard let id = retry?.submissionID ?? uploadingTo else { return nil }
        return KeptSent(submissionID: id, arrived: arrived)
    }

    var unansweredKeys: [String: SubmissionSendKeys.Attempt] { sendKeys.unanswered }

    func restoreSendKeys(_ keys: [String: SubmissionSendKeys.Attempt]) {
        sendKeys.restore(keys)
    }

    func resume(submissionID: String) {
        retry = Retry(submissionID: submissionID, mayHaveStrays: false)
        changedServer = true
    }

    func send(_ delivery: Delivery, draft: StationDraft, service: TowerbirdService, beforeSending: BeforeSending) async -> Bool {
        if isLocked { return await retryPhotos(draft.action, photos: draft.photos, service: service, beforeSending: beforeSending) }
        do {
            switch delivery {
            case .submit:
                let change = draft.payload()
                return try await propose(change, standsWithoutUploads: draft.standsWithoutUploads(change.edits), photos: draft.photos, service: service, beforeSending: beforeSending)
            case let .save(id, patch):
                return try await save(id, patch: patch, photos: draft.photos, service: service, beforeSending: beforeSending)
            }
        } catch {
            failure = Failure(title: delivery.failureTitle, message: Self.reason(for: error), canRetry: false)
            return false
        }
    }

    private func propose(_ change: SubmissionChange, standsWithoutUploads: Bool, photos: PhotoDraft, service: TowerbirdService, beforeSending: BeforeSending) async throws -> Bool {
        var change = change
        let uploads = change.action == .delete ? [] : photos.uploads
        if let picks = photos.picks.allowed(for: change.action) {
            change.photos = SubmissionPhotosInput(picks: picks, uploadCount: uploads.count)
        }
        let id = try await create(change, service: service, beforeSending: beforeSending)
        changedServer = true
        guard !uploads.isEmpty else { return true }
        photos.attach(to: id)
        uploadingTo = id
        defer { uploadingTo = nil }
        let result = await upload(to: id, edits: [], leftovers: .keep, uploads: uploads, photos: photos, service: service, beforeSending: beforeSending)
        // Withdrawing also deletes the photos that arrived, so the draft keeps them all
        if let upload = result.uploadFailure, !standsWithoutUploads, (try? await service.withdrawSubmission(id)) != nil {
            changedServer = false
            forgetKeys(of: uploads, in: id)
            photos.detach()
            failure = Failure(title: Delivery.submitFailureTitle, message: Self.nothingSent(upload.reason), canRetry: false)
            return false
        }
        photos.settle(result, storing: nil)
        guard result.uploadFailure != nil else { return true }
        retry = Retry(submissionID: id, mayHaveStrays: result.mayHaveStrays)
        failure = Self.failure(for: result)
        return false
    }

    private func create(_ change: SubmissionChange, service: TowerbirdService, beforeSending: BeforeSending) async throws -> String {
        let body = try TowerbirdService.submissionBody(change)
        let key = sendKeys.key(for: body)
        await beforeSending()
        do {
            let id = try await service.createSubmission(body, idempotencyKey: key)
            sendKeys.forget(body)
            return id
        } catch {
            if let error = error as? APIError, !error.leavesResultUnknown { sendKeys.forget(body) }
            throw error
        }
    }

    private func save(_ id: String, patch: SubmissionPatch, photos: PhotoDraft, service: TowerbirdService, beforeSending: BeforeSending) async throws -> Bool {
        if !patch.isEmpty {
            try await service.updateSubmission(id, with: patch)
            changedServer = true
        }
        let uploads = photos.uploads
        if !uploads.isEmpty { uploadingTo = id }
        defer { uploadingTo = nil }
        let result = await upload(to: id, edits: photos.photoEdits, leftovers: .keep, uploads: uploads, photos: photos, service: service, beforeSending: beforeSending)
        photos.settle(result, storing: patch.photos)
        if result.isComplete { return true }
        let changedNow = !patch.isEmpty || !result.sentEdits.isEmpty || !result.sentKeys.isEmpty || result.mayHaveStrays
        guard changedNow else {
            let reason = result.uploadFailure.map { Self.nothingSent($0.reason) } ?? result.editFailure ?? ""
            failure = Failure(title: Delivery.saveFailureTitle, message: reason, canRetry: false)
            return false
        }
        retry = Retry(submissionID: id, mayHaveStrays: result.mayHaveStrays)
        failure = Self.failure(for: result)
        return false
    }

    private func retryPhotos(_ action: Submission.Action, photos: PhotoDraft, service: TowerbirdService, beforeSending: BeforeSending) async -> Bool {
        guard let retry else { return true }
        let picks = photos.changedPicks(for: action)
        if let picks {
            do {
                try await service.updateSubmission(retry.submissionID, with: SubmissionPatch(edits: .init(), replaced: [], note: nil, photos: picks))
                changedServer = true
            } catch {
                failure = Failure(title: String(localized: "Couldn't Upload the Photos"), message: SubmissionPhotoMessages.reason(for: error), canRetry: true)
                return false
            }
        }
        let known = retry.mayHaveStrays ? photos.uploaded : nil
        let leftovers = known.map { SubmissionPhotoLeftovers.clear(keeping: Set($0.map(\.id))) } ?? .keep
        let result = await upload(to: retry.submissionID, edits: photos.photoEdits, leftovers: leftovers, uploads: photos.uploads, photos: photos, service: service, beforeSending: beforeSending)
        photos.settle(result, storing: picks)
        if result.isComplete {
            self.retry = nil
            return true
        }
        self.retry?.mayHaveStrays = result.mayHaveStrays || (retry.mayHaveStrays && known == nil)
        failure = Self.failure(for: result)
        return false
    }

    private func upload(
        to id: String,
        edits: [SubmissionPhotoEditRequest],
        leftovers: SubmissionPhotoLeftovers,
        uploads: [SubmissionPhotoUpload],
        photos: PhotoDraft,
        service: TowerbirdService,
        beforeSending: BeforeSending
    ) async -> SubmissionPhotoSendResult {
        arrived = []
        let result = await SubmissionPhotoSender.send(
            id,
            edits: edits,
            leftovers: leftovers,
            uploads: uploads,
            service: service
        ) { sent, upload, replacesKey in
            progress = Progress(current: sent + 1, total: uploads.count)
            arrived = uploads.prefix(sent).map(\.key)
            let identity = upload.identity(in: id)
            if replacesKey { sendKeys.forget(identity) }
            let wasSentBefore = sendKeys.isUnanswered(identity)
            let key = sendKeys.key(for: identity)
            await beforeSending()
            return SubmissionPhotoKey(value: key, wasSentBefore: wasSentBefore)
        }
        progress = nil
        forgetKeys(of: uploads.filter { result.isAnswered($0.key) }, in: id)
        if !result.sentKeys.isEmpty || !result.sentEdits.isEmpty { changedServer = true }
        if let upload = result.uploadFailure, upload.refusesPhoto, let key = upload.key { photos.refuse(key, reason: upload.reason) }
        return result
    }

    private func forgetKeys(of uploads: [SubmissionPhotoUpload], in submissionID: String) {
        for upload in uploads { sendKeys.forget(upload.identity(in: submissionID)) }
    }

    private static func reason(for error: Error) -> String {
        guard case let .http(_, _, message)? = error as? APIError else { return error.localizedDescription }
        let reasons = message.details.compactMap { detail -> String? in
            guard let reason = detail.validationMessage?.nonBlankValue else { return nil }
            guard let field = detail.field?.split(separator: "/").last(where: { Int($0) == nil }) else { return reason }
            return "\(FieldText.label(for: String(field))): \(reason)"
        }
        return reasons.isEmpty ? error.localizedDescription : reasons.joined(separator: "\n")
    }

    private static func nothingSent(_ reason: String) -> String {
        String(localized: "Couldn't upload the photos. Nothing was sent. Your photos are still here.") + "\n\n" + reason
    }

    private static func failure(for result: SubmissionPhotoSendResult) -> Failure {
        if let upload = result.uploadFailure {
            let summary = result.sentKeys.isEmpty
                ? String(localized: "Your other changes were sent, but the photos weren't added.")
                : String(localized: "Some photos were sent. Try again to send the rest.")
            return Failure(title: String(localized: "Couldn't Upload the Photos"), message: summary + "\n\n" + upload.reason, canRetry: true)
        }
        return Failure(
            title: String(localized: "Couldn't Save Photo Changes"),
            message: String(localized: "Changes to uploaded photos weren't saved.") + (result.editFailure.map { "\n\n" + $0 } ?? ""),
            canRetry: true
        )
    }
}
