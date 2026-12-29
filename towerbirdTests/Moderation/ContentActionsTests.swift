import Foundation
import Synchronization
import Testing
@testable import towerbird

@MainActor
struct ContentActionsTests {
    private final class Backend: Sendable {
        private let log = Mutex<[String]>([])
        let isFailing = SwitchingAccounts.Switch()

        var requests: [String] { log.withLock { $0 } }

        func answer(_ request: URLRequest) -> StubURLProtocol.Answer {
            log.withLock { $0.append("\(request.httpMethod ?? "") \(request.url?.path().components(separatedBy: "/api/v2").last ?? "")") }
            return isFailing.isOn ? (500, "{}") : (204, "")
        }
    }

    private static let author = UserRef(id: "u1", username: "spammer", name: nil, image: nil)

    private static func comment(_ id: String) throws -> towerbird.Comment {
        try JSONDecoder.api.decode(towerbird.Comment.self, from: Data(#"{"id":"\#(id)","content":"Spam","createdAt":"2026-03-01T10:00:00Z"}"#.utf8))
    }

    private static func signedIn(_ host: String, _ backend: Backend) async throws -> (accounts: SwitchingAccounts, store: ModerationStore) {
        let accounts = try SwitchingAccounts(host) { request, _ in backend.answer(request) }
        await accounts.signIn(as: "me")
        return (accounts, ModerationStore(service: accounts.service, auth: accounts.auth))
    }

    @Test
    func anActionWaitsForASignInThatAllowsIt() async throws {
        let backend = Backend()
        let accounts = try SwitchingAccounts("moderation-guest-tests.invalid") { request, _ in backend.answer(request) }
        let store = ModerationStore(service: accounts.service, auth: accounts.auth)
        let actions = ContentActions()
        let hide = ContentActions.Action.hide("c1", author: Self.author)

        await actions.start(hide, auth: accounts.auth, store: store)
        #expect(actions.awaitingSignIn == hide)
        #expect(backend.requests.isEmpty)

        await accounts.signIn(as: "me")
        await actions.start(hide, auth: accounts.auth, store: store)
        #expect(backend.requests == ["PUT /me/hidden-content/comment/c1"])
    }

    @Test
    func nothingIsSentForYourOwnComment() async throws {
        let backend = Backend()
        let (accounts, store) = try await Self.signedIn("moderation-own-tests.invalid", backend)
        let actions = ContentActions()

        await actions.start(.hide("c1", author: UserRef(id: "me", username: nil, name: nil, image: nil)), auth: accounts.auth, store: store)

        #expect(backend.requests.isEmpty)
        #expect(actions.undoable == nil)
    }

    @Test
    func aHiddenCommentDisappearsAtOnceAndUndoLoadsItAgain() async throws {
        let backend = Backend()
        let (accounts, store) = try await Self.signedIn("moderation-undo-tests.invalid", backend)
        let actions = ContentActions()
        let start = store.revision
        let comment = try Self.comment("c1")

        await actions.start(.hide("c1", author: Self.author), auth: accounts.auth, store: store)
        #expect(actions.undoable == .hidden("c1"))
        #expect(!store.shows(comment, by: Self.author))
        #expect(store.revision == start)

        await actions.undo(.hidden("c1"), in: store)
        #expect(actions.undoable == nil)
        #expect(store.shows(comment, by: Self.author))
        #expect(store.revision.change == start.change + 1)
        #expect(backend.requests == ["PUT /me/hidden-content/comment/c1", "DELETE /me/hidden-content/comment/c1"])
    }

    @Test
    func blockingAsksFirstAndUnblockingBringsTheCommentsBack() async throws {
        let backend = Backend()
        let (accounts, store) = try await Self.signedIn("moderation-block-tests.invalid", backend)
        let actions = ContentActions()
        let start = store.revision

        await actions.start(.block(Self.author), auth: accounts.auth, store: store)
        #expect(actions.blocking == Self.author)
        #expect(backend.requests.isEmpty)

        backend.isFailing.isOn = true
        await actions.block(Self.author, in: store)
        #expect(actions.errorMessage != nil)
        #expect(actions.undoable == nil)
        #expect(store.revision == start)

        backend.isFailing.isOn = false
        await actions.block(Self.author, in: store)
        #expect(actions.undoable == .blocked(Self.author))
        #expect(backend.requests.last == "PUT /me/blocked-users/u1")
        #expect(!store.shows(try Self.comment("c1"), by: Self.author))
        #expect(store.shows(try Self.comment("c2"), by: nil))

        await actions.start(.unblock(Self.author), auth: accounts.auth, store: store)
        #expect(backend.requests.last == "DELETE /me/blocked-users/u1")
        #expect(actions.undoable == nil)
        #expect(store.shows(try Self.comment("c1"), by: Self.author))
    }

    @Test
    func anotherAccountDoesNotInheritWhatWasBlocked() async throws {
        let (accounts, store) = try await Self.signedIn("moderation-switch-tests.invalid", Backend())
        try await store.setBlocked(true, userID: "u1")
        let start = store.revision

        await accounts.signIn(as: "other")

        #expect(!store.hasBlocked("u1"))
        #expect(store.revision.account == start.account + 1)
    }

    @Test
    func blockingAfterAReportIsAskedOnlyOnceTheReportHasClosed() {
        let actions = ContentActions()
        actions.reported = ReportSubject(target: .comment("c1"), author: Self.author)

        actions.offerBlock(of: Self.author)
        #expect(actions.reported == nil)
        #expect(actions.blocking == nil)

        actions.reportDidClose()
        #expect(actions.blocking == Self.author)

        actions.blocking = nil
        actions.reportDidClose()
        #expect(actions.blocking == nil)
    }

    @Test
    func aReportedCommentDisappearsButItsAuthorStays() async throws {
        let (_, store) = try await Self.signedIn("moderation-report-tests.invalid", Backend())

        try await store.report(.comment("c1"), reason: .spam, note: nil)

        #expect(!store.shows(try Self.comment("c1"), by: Self.author))
        #expect(store.shows(try Self.comment("c2"), by: Self.author))
    }
}
