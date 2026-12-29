import Foundation
import Synchronization
import Testing
@testable import towerbird

@Suite @MainActor
struct SubmissionSendingTests {
    private final class Requests: Sendable {
        private let sent = Mutex<[(line: String, key: String?)]>([])

        var all: [String] { sent.withLock { $0.map(\.line) } }
        var photoKeys: [String?] { sent.withLock { $0.filter { $0.line == "POST photos" }.map(\.key) } }

        func add(_ request: URLRequest) -> String {
            let line = "\(request.httpMethod ?? "") \(request.url?.lastPathComponent ?? "")"
            sent.withLock { $0.append((line, request.value(forHTTPHeaderField: "X-Idempotency-Key"))) }
            return line
        }
    }

    private nonisolated static let created: StubURLProtocol.Answer = (200, #"{"data":[{"id":"s1"}]}"#)

    private let requests = Requests()
    private let sending = SubmissionSending()

    private func service(_ host: String, answer: @escaping @Sendable (_ request: String, _ sentBefore: [String]) -> StubURLProtocol.Answer?) throws -> TowerbirdService {
        let server = try Server.parse(host).get()
        let configuration = StubURLProtocol.configuration(for: server) { [requests] request, _ in
            let sentBefore = requests.all
            return answer(requests.add(request), sentBefore)
        }
        let signedIn = OAuthTokens(accessToken: "token", refreshToken: nil, expiresAt: .distantFuture)
        let tokens = TokenStore(server: server, stored: signedIn, session: URLSession(configuration: configuration))
        return TowerbirdService(api: APIClient(tokens: tokens, server: server, configuration: configuration))
    }

    private func draft(with photo: PhotoDraft.NewPhoto) -> StationDraft {
        let draft = EditFixtures.draft(EditFixtures.station())
        draft.photos.add(PreparedSubmissionPhoto(file: photo.file, takenAt: nil))
        return draft
    }

    private func send(_ draft: StationDraft, _ service: TowerbirdService, beforeSending: SubmissionSending.BeforeSending = {}) async -> Bool {
        await sending.send(.submit, draft: draft, service: service, beforeSending: beforeSending)
    }

    @Test func aSubmissionOfOnlyPhotosIsWithdrawnWhenTheyFail() async throws {
        let photo = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(photo.file) }
        let draft = draft(with: photo)
        let service = try service("withdrawn.invalid") { request, _ in
            switch request {
            case "POST submissions": Self.created
            case "POST photos": (400, #"{"errors":[{"code":"PHOTO_TOO_BLURRY"}]}"#)
            default: (200, "{}")
            }
        }

        let isSent = await send(draft, service)

        #expect(!isSent)
        #expect(requests.all == ["POST submissions", "POST photos", "DELETE s1"])
        #expect(!sending.isLocked)
        #expect(!sending.changedServer)
        #expect(draft.photos.submissionID == nil)
        #expect(draft.photos.added.count == 1)
    }

    @Test func aSubmissionThatCouldNotBeWithdrawnWaitsForItsPhotos() async throws {
        let photo = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(photo.file) }
        let draft = draft(with: photo)
        let service = try service("not-withdrawn.invalid") { request, _ in
            request == "POST submissions" ? Self.created : (500, "{}")
        }

        let isSent = await send(draft, service)

        #expect(!isSent)
        #expect(requests.all.last == "DELETE s1")
        #expect(sending.keptSent?.submissionID == "s1")
        #expect(sending.changedServer)
        #expect(draft.photos.added.count == 1)
    }

    @Test func aRetryFirstDeletesThePhotoThatMayHaveArrived() async throws {
        let photo = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(photo.file) }
        let draft = draft(with: photo)
        draft.setNotes("Mast")
        let stray = PhotoFixtures.answer("stray")
        let stored = PhotoFixtures.answer("u1")
        let service = try service("strays.invalid") { request, sentBefore in
            switch request {
            case "POST submissions": Self.created
            case "POST photos": [nil, (200, stray), (200, stored)][sentBefore.count { $0 == request }]
            case "GET photos": (200, sentBefore.contains("DELETE stray") ? #"{"data":[]}"# : stray)
            default: (200, "{}")
            }
        }

        let isSentAtFirst = await send(draft, service)
        #expect(!isSentAtFirst)
        #expect(sending.mayHaveStrays)

        let isSent = await send(draft, service)

        #expect(isSent)
        #expect(requests.all == ["POST submissions", "POST photos", "GET photos", "DELETE stray", "POST photos", "GET photos", "POST photos"])
        #expect(Set(requests.photoKeys).count == 2)
        #expect(!sending.isLocked)
        #expect(draft.photos.added.isEmpty)
        #expect(draft.photos.uploaded?.map(\.id) == ["u1"])
    }

    @Test(arguments: [true, false])
    func aResumedFormStoresTheInterruptedPhotoOnce(isStillHeld: Bool) async throws {
        let photo = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(photo.file) }
        let draft = draft(with: photo)
        draft.setNotes("Mast")
        let first = PhotoFixtures.answer("u1")
        let second = PhotoFixtures.answer("u2")
        let service = try service("resumed-\(isStillHeld).invalid") { request, sentBefore in
            switch request {
            case "POST photos": [nil, (200, first), (200, second)][sentBefore.count { $0 == request }]
            case "GET photos": (200, isStillHeld ? first : #"{"data":[]}"#)
            default: Self.created
            }
        }
        var kept: [String: SubmissionSendKeys.Attempt] = [:]
        _ = await send(draft, service) { kept = sending.unansweredKeys }
        let resumed = SubmissionSending()
        resumed.restoreSendKeys(kept)
        resumed.resume(submissionID: "s1")

        let isSent = await resumed.send(.submit, draft: draft, service: service, beforeSending: {})

        let keys = requests.photoKeys
        #expect(isSent)
        #expect(keys.count == (isStillHeld ? 2 : 3))
        #expect(keys[1] == keys[0])
        #expect(Set(keys).count == (isStillHeld ? 1 : 2))
        #expect(draft.photos.uploaded?.map(\.id) == [isStillHeld ? "u1" : "u2"])
        #expect(resumed.unansweredKeys.isEmpty)
    }

    @Test func theFormKeepsWhichPhotosArrivedBeforeTheNextOneIsSent() async throws {
        let photos = try [PhotoFixtures.stored(), PhotoFixtures.stored()]
        defer { photos.forEach { SubmissionPhotoFiles.remove($0.file) } }
        let draft = draft(with: photos[0])
        draft.photos.add(PreparedSubmissionPhoto(file: photos[1].file, takenAt: nil))
        draft.setNotes("Mast")
        let first = draft.photos.added[0].id
        let answers = [PhotoFixtures.answer("u1"), PhotoFixtures.answer("u2")]
        let service = try service("arrived.invalid") { request, sentBefore in
            request == "POST photos" ? (200, answers[sentBefore.contains(request) ? 1 : 0]) : Self.created
        }
        var kept: [KeptSent] = []

        let isSent = await send(draft, service) { if let sent = sending.keptSent { kept.append(sent) } }

        #expect(isSent)
        #expect(kept.map(\.arrived) == [[], [first]])
    }

    @Test func aRepeatedUploadThatCannotBeCheckedKeepsItsKey() async throws {
        let photo = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(photo.file) }
        let draft = draft(with: photo)
        let stored = PhotoFixtures.answer("u1")
        let service = try service("unchecked.invalid") { request, _ in
            request == "GET photos" ? (429, "{}") : (200, stored)
        }
        let upload = try #require(draft.photos.uploads.first)
        var before = SubmissionSendKeys()
        let key = before.key(for: upload.identity(in: "s1"))
        sending.restoreSendKeys(before.unanswered)
        sending.resume(submissionID: "s1")

        let isSent = await send(draft, service)

        #expect(!isSent)
        #expect(sending.unansweredKeys.values.map(\.key) == [key])
        #expect(draft.photos.added.count == 1)
    }

    @Test func aRepeatedRefusalIsAskedAgainWithANewKey() async throws {
        let photo = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(photo.file) }
        let draft = draft(with: photo)
        let stored = PhotoFixtures.answer("u1")
        let service = try service("refused.invalid") { request, sentBefore in
            sentBefore.contains(request) ? (200, stored) : (400, #"{"errors":[{"code":"BAD_REQUEST"}]}"#)
        }
        let upload = try #require(draft.photos.uploads.first)
        var before = SubmissionSendKeys()
        _ = before.key(for: upload.identity(in: "s1"))
        sending.restoreSendKeys(before.unanswered)
        sending.resume(submissionID: "s1")

        let isSent = await send(draft, service)

        #expect(isSent)
        #expect(requests.all == ["POST photos", "POST photos"])
        #expect(Set(requests.photoKeys).count == 2)
    }
}
