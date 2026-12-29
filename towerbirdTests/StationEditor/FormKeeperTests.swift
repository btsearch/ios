import Foundation
import Testing
@testable import towerbird

@Suite(.serialized) @MainActor
struct FormKeeperTests {
    private let server = try! Server.parse("keeper.example.org").get()
    private let catalog = EditFixtures.catalog()

    private func newDraft() -> StationDraft {
        StationDraft(newStationWith: EditConventions(country: nil, operator: nil), operatorID: nil)
    }

    private func keeper(for draft: StationDraft, quietTime: Duration = .seconds(1)) -> FormKeeper {
        FormKeeper(.station(1), draft: draft, sending: SubmissionSending(), quietTime: quietTime)
    }

    private var service: TowerbirdService {
        TowerbirdService(api: APIClient(tokens: TokenStore(server: server), server: server))
    }

    private func answering(_ status: Int, _ body: String) -> TowerbirdService {
        let configuration = StubURLProtocol.configuration(for: server) { _, _ in (status, body) }
        let signedIn = OAuthTokens(accessToken: "token", refreshToken: nil, expiresAt: .distantFuture)
        let tokens = TokenStore(server: server, stored: signedIn, session: URLSession(configuration: configuration))
        return TowerbirdService(api: APIClient(tokens: tokens, server: server, configuration: configuration))
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    @Test func aSignedOutAccountsFolderIsNeverWrittenAgain() async {
        defer { server.storage.erase() }
        let draft = newDraft()
        let keeper = keeper(for: draft)
        await keeper.open(account: "user-1", server: server, service: service, catalog: catalog)
        #expect(keeper.phase == .keeping)

        await keeper.open(account: nil, server: server, service: service, catalog: catalog)
        draft.setNotes("Roof")
        keeper.saveBlocking()

        #expect(keeper.phase == .waiting)
        #expect(!exists(server.storage.keptFormsFolder(account: "user-1")))
    }

    @Test func aSaveWaitingWhenTheAccountSignsOutNeverWritesItsFolder() async throws {
        defer { server.storage.erase() }
        let signedIn = OAuthTokens(accessToken: "token", refreshToken: nil, expiresAt: .distantFuture)
        try Keychain.set(JSONEncoder().encode(signedIn), for: server.storage.tokensAccount)
        UserDefaults.standard.set("user-1", forKey: server.storage.key(.accountID))
        let tokens = TokenStore(server: server)
        let auth = AuthManager(tokens: tokens, server: server)
        let draft = newDraft()
        let keeper = keeper(for: draft, quietTime: .milliseconds(10))
        keeper.follow(auth)
        await keeper.open(account: auth.accountID, server: server, service: service, catalog: catalog)
        #expect(keeper.phase == .keeping)

        draft.setNotes("Roof")
        keeper.draftChanged()
        await auth.signOut()
        try await Task.sleep(for: .milliseconds(300))

        #expect(keeper.phase == .waiting)
        #expect(!exists(server.storage.keptFormsFolder(account: "user-1")))
    }

    @Test func anotherAccountKeepsTheFormInItsOwnFolder() async {
        defer { server.storage.erase() }
        let draft = newDraft()
        let keeper = keeper(for: draft)
        await keeper.open(account: "user-1", server: server, service: service, catalog: catalog)

        await keeper.open(account: "user-2", server: server, service: service, catalog: catalog)
        draft.setNotes("Roof")
        keeper.saveBlocking()

        #expect(keeper.phase == .keeping)
        #expect(!exists(server.storage.keptFormsFolder(account: "user-1")))
        #expect(exists(server.storage.keptFormsFolder(account: "user-2")))
    }

    @Test(arguments: [(500, "{}"), (200, "{}")])
    func aSentFormWithAnUnclearStatusComesBackWithoutThePhotosThatArrived(_ status: Int, _ body: String) async throws {
        defer { server.storage.erase() }
        let arrived = try PhotoFixtures.stored()
        let left = try PhotoFixtures.stored()
        defer { [arrived, left].forEach { SubmissionPhotoFiles.remove($0.file) } }
        let base = newDraft().snapshot
        var edited = base
        edited.photos.added = [arrived, left]
        let kept = KeptForm(base: base, edited: edited, sent: KeptSent(submissionID: "s1", arrived: [arrived.id]), sendKeys: [:], origin: nil)
        let key = FormKey(server: server, account: "user-1", form: KeptFormSlot.station(1).name)
        let data = try JSONEncoder().encode(kept)
        try #require(EditFormStore.writeImmediately(key, data))
        let draft = newDraft()
        let sending = SubmissionSending()
        let keeper = FormKeeper(.station(1), draft: draft, sending: sending)

        await keeper.open(account: "user-1", server: server, service: answering(status, body), catalog: catalog)

        #expect(keeper.phase == .keeping)
        #expect(sending.keptSent?.submissionID == "s1")
        #expect(draft.photos.submissionID == "s1")
        #expect(draft.photos.added == [left])
    }
}
