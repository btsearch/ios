import Foundation

struct SubmissionPhotoUpload: Sendable {
    let key: UUID
    let file: URL
    let note: String?
    let takenAt: Date?
    let isMain: Bool

    func identity(in submissionID: String) -> Data {
        Data([submissionID, key.uuidString, note ?? "", takenAt.map(APIDate.string) ?? "", String(isMain)].joined(separator: "\n").utf8)
    }
}

struct SubmissionPhotoKey: Sendable {
    let value: String
    let wasSentBefore: Bool
}

struct SubmissionPhotoEditRequest: Sendable {
    let photoID: String
    let edit: SubmissionPhotoEdit
}

struct SubmissionPhotoSendResult: Sendable {
    struct UploadFailure: Sendable {
        let reason: String
        let key: UUID?
        let refusesPhoto: Bool
    }

    var sentKeys: Set<UUID> = []
    var uploadedPhotos: [SubmissionPhoto] = []
    var sentEdits: [SubmissionPhotoEditRequest] = []
    var mayHaveStrays = false
    var failedEdits = 0
    var editFailure: String?
    var uploadFailure: UploadFailure?

    var isComplete: Bool { uploadFailure == nil && failedEdits == 0 }

    func isAnswered(_ key: UUID) -> Bool {
        sentKeys.contains(key) || (uploadFailure?.key == key && !mayHaveStrays)
    }
}

enum SubmissionPhotoLeftovers: Sendable {
    case keep
    case clear(keeping: Set<String>)
}

enum SubmissionPhotoSender {
    static func send(
        _ submissionID: String,
        edits: [SubmissionPhotoEditRequest],
        leftovers: SubmissionPhotoLeftovers,
        uploads: [SubmissionPhotoUpload],
        service: TowerbirdService,
        nextKey: @MainActor (_ sent: Int, _ upload: SubmissionPhotoUpload, _ replacesKey: Bool) async -> SubmissionPhotoKey
    ) async -> SubmissionPhotoSendResult {
        var result = SubmissionPhotoSendResult()
        for request in edits {
            do {
                try await service.updateSubmissionPhoto(submissionID, photoID: request.photoID, with: request.edit)
                result.sentEdits.append(request)
            } catch {
                result.failedEdits += 1
                result.editFailure = SubmissionPhotoMessages.reason(for: error)
            }
        }

        do {
            if case let .clear(kept) = leftovers {
                for photo in try await service.submissionPhotos(submissionID) where !kept.contains(photo.id) {
                    try await service.deleteSubmissionPhoto(submissionID, photoID: photo.id)
                }
            }
        } catch {
            result.mayHaveStrays = true
            result.uploadFailure = .init(reason: SubmissionPhotoMessages.reason(for: error), key: nil, refusesPhoto: false)
            return result
        }

        for (index, upload) in uploads.enumerated() {
            do {
                result.uploadedPhotos += try await store(upload, in: submissionID, service: service) { await nextKey(index, upload, $0) }
                result.sentKeys.insert(upload.key)
            } catch {
                result.mayHaveStrays = Self.mayHaveArrived(error)
                result.uploadFailure = .init(reason: SubmissionPhotoMessages.reason(for: error), key: upload.key, refusesPhoto: SubmissionPhotoMessages.refusesPhoto(error))
                return result
            }
        }
        return result
    }

    // The server repeats its answer for a known key, even for a photo deleted since
    private static func store(
        _ upload: SubmissionPhotoUpload,
        in submissionID: String,
        service: TowerbirdService,
        nextKey: @MainActor (_ replacesKey: Bool) async -> SubmissionPhotoKey
    ) async throws -> [SubmissionPhoto] {
        func send(_ key: SubmissionPhotoKey) async throws -> [SubmissionPhoto] {
            try await service.uploadSubmissionPhoto(submissionID, file: upload.file, note: upload.note, takenAt: upload.takenAt, isMain: upload.isMain, idempotencyKey: key.value)
        }

        func holds(_ photos: [SubmissionPhoto]) async throws -> Bool {
            do {
                return Set(photos.map(\.id)).isSubset(of: try await service.submissionPhotos(submissionID).map(\.id))
            } catch {
                throw APIError.transport(SubmissionPhotoMessages.reason(for: error))
            }
        }

        let key = await nextKey(false)
        guard key.wasSentBefore else { return try await send(key) }
        do {
            let answered = try await send(key)
            if try await holds(answered) { return answered }
        } catch where !mayHaveArrived(error) {
            // The repeated refusal can be about a body that was cut off
        }
        return try await send(await nextKey(true))
    }

    private static func mayHaveArrived(_ error: Error) -> Bool {
        if let error = error as? APIError { return error.leavesResultUnknown }
        return error is CancellationError
    }
}
