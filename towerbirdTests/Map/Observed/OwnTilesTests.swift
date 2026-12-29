import Foundation
import Testing
@testable import towerbird

@MainActor
struct OwnTilesTests {
    private static let api = URL(string: "https://own-tiles.example.org/api/v2")!
    private nonisolated static let ownTile = URL(string: "https://own-tiles.example.org/api/v2/observed/trails/mine/12/1/2?operatorIds=1")!
    private static let ownCoverage = URL(string: "https://own-tiles.example.org/api/v2/observed/coverage/mine/tilejson?observedCellIds=1")!
    private static let everyonesTile = URL(string: "https://own-tiles.example.org/api/v2/observed/trails/12/1/2?operatorIds=1")!

    private static func lease(_ authorization: String) -> AuthorizationLease {
        AuthorizationLease(authorization: authorization, expiresAt: .now.addingTimeInterval(3600))
    }

    @Test
    func theTokenIsRenewedJustBeforeItStopsCountingAsFresh() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(OwnTilesKeeper.renewalWait(until: now.addingTimeInterval(3600), now: now) == .seconds(3541))
        #expect(OwnTilesKeeper.renewalWait(until: now.addingTimeInterval(30), now: now) == .seconds(5))
        #expect(OwnTilesKeeper.renewalWait(until: now.addingTimeInterval(-10), now: now) == .seconds(5))
    }

    @Test
    func aRejectedTileRenewsTheTokenAtMostOnceAMinute() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(OwnTilesKeeper.mayRenew(after: nil, now: now))
        #expect(!OwnTilesKeeper.mayRenew(after: now.addingTimeInterval(-30), now: now))
        #expect(OwnTilesKeeper.mayRenew(after: now.addingTimeInterval(-60), now: now))
    }

    @Test
    func onlyOwnTilesAnsweredWith401Or403AreRefusals() {
        func status(_ url: URL, _ status: Int?) -> OwnTileRefusal.Status? {
            MapTileFailure(url: url, status: status, sentAuthorization: "Bearer t").ownTileRefusal?.status
        }

        #expect(status(Self.ownTile, 401) == .unauthorized)
        #expect(status(Self.ownCoverage, 403) == .forbidden)
        #expect(status(Self.ownTile, 500) == nil)
        #expect(status(Self.ownTile, nil) == nil)
        #expect(status(Self.everyonesTile, 401) == nil)
    }

    @Test
    func aRefusalIsJudgedAgainstTheTokenHandedOutNow() throws {
        let grant = OwnTilesAuthorization()
        let otherHost = try #require(URL(string: "https://other.example.org/api/v2/observed/trails/mine/12/1/2?operatorIds=1"))
        func verdict(_ status: OwnTileRefusal.Status, _ url: URL = Self.ownTile, sent: String?) -> OwnTileVerdict? {
            grant.verdict(on: OwnTileRefusal(status, url: url, sentAuthorization: sent))
        }

        #expect(verdict(.unauthorized, sent: nil) == nil)
        #expect(verdict(.unauthorized, otherHost, sent: nil) == nil)
        #expect(verdict(.forbidden, sent: "Bearer a") == nil)

        grant.allow("Bearer b", under: Self.api)
        #expect(verdict(.unauthorized, sent: "Bearer b") == .expired(sentAuthorization: "Bearer b"))
        #expect(verdict(.unauthorized, sent: "Bearer a") == nil)
        #expect(verdict(.unauthorized, sent: nil) == nil)
        #expect(verdict(.unauthorized, otherHost, sent: nil) == .refused)
        #expect(verdict(.forbidden, sent: "Bearer a") == nil)
        #expect(verdict(.forbidden, sent: "Bearer b") == .refused)

        grant.revoke()
        #expect(verdict(.unauthorized, otherHost, sent: nil) == nil)
        #expect(verdict(.forbidden, sent: "Bearer b") == nil)
    }

    @Test
    func aStaleRefusalLeavesANewAccountsTilesAlone() async throws {
        let grant = OwnTilesAuthorization()
        var refusals = 0
        var account = "Bearer a"
        let keeper = OwnTilesKeeper(api: Self.api, grant: grant, clearCache: { $0() }) { _ in Self.lease(account) }
        keeper.onRefused = { refusals += 1 }
        keeper.keep(true)
        try await waitUntil { keeper.isReady }
        account = "Bearer b"
        keeper.accountDidChange()
        try await waitUntil { grant.current == "Bearer b" }

        keeper.tileWasRefused(OwnTileRefusal(.forbidden, url: Self.ownTile, sentAuthorization: "Bearer a"))
        keeper.tileWasRefused(OwnTileRefusal(.unauthorized, url: Self.ownTile, sentAuthorization: nil))
        #expect(refusals == 0)
        #expect(keeper.isReady)

        keeper.tileWasRefused(OwnTileRefusal(.forbidden, url: Self.ownTile, sentAuthorization: "Bearer b"))
        #expect(refusals == 1)
        #expect(!keeper.isReady)
    }

    @Test
    func anUnauthorizedOwnTileIsNoTrailsFailure() {
        #expect(MapTileFailure(url: Self.ownTile, status: 401, sentAuthorization: "Bearer t").trailsSourceKey == nil)
        #expect(MapTileFailure(url: Self.ownTile, status: 500, sentAuthorization: "Bearer t").trailsSourceKey == "mine:1")
        #expect(MapTileFailure(url: Self.everyonesTile, status: 401, sentAuthorization: nil).trailsSourceKey == "1")
    }

    @Test
    func ownTileRequestsAloneCarryTheToken() throws {
        let grant = OwnTilesAuthorization()
        grant.allow("Bearer t", under: Self.api)

        #expect(grant.authorization(for: Self.ownCoverage) == "Bearer t")
        #expect(grant.authorization(for: Self.ownTile) == "Bearer t")
        #expect(grant.authorization(for: Self.everyonesTile) == nil)
        #expect(grant.authorization(for: try #require(URL(string: "https://other.example.org/api/v2/observed/coverage/mine/12/1/2"))) == nil)

        grant.revoke()
        #expect(grant.authorization(for: Self.ownCoverage) == nil)
    }

    @Test
    func aFailedTileReportsTheTokenItWasSentWith() {
        let grant = OwnTilesAuthorization()
        grant.allow("Bearer t", under: Self.api)

        #expect(grant.authorize(Self.ownTile) == "Bearer t")
        #expect(grant.authorize(Self.everyonesTile) == nil)
        grant.allow("Bearer u", under: Self.api)
        #expect(grant.takeSent(for: Self.ownTile) == "Bearer t")
        #expect(grant.takeSent(for: Self.ownTile) == nil)
        #expect(grant.takeSent(for: Self.everyonesTile) == nil)
    }

    @Test
    func theKeeperHandsMapLibreTheTokenWhileOwnTilesAreNeeded() async throws {
        let server = try Server.parse("own-tiles.example.org").get()
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600), scope: "read:observations"))
        let auth = AuthManager(tokens: tokens, server: server)
        let grant = OwnTilesAuthorization()
        let keeper = OwnTilesKeeper(auth: auth, api: server.apiURL, grant: grant)

        keeper.keep(true)
        try await waitUntil { keeper.isReady }

        #expect(grant.authorization(for: Self.ownTile) == "Bearer t")

        keeper.keep(false)
        #expect(!keeper.isReady)
        #expect(grant.authorization(for: Self.ownTile) == nil)
    }

    @Test
    func anUnauthorizedTileRenewsTheTokenOnceAndARejectedRenewalGivesUp() async throws {
        let grant = OwnTilesAuthorization()
        var asked: [String?] = []
        var refusals = 0
        let keeper = OwnTilesKeeper(api: Self.api, grant: grant) { rejected in
            asked.append(rejected)
            return Self.lease(rejected == nil ? "Bearer 1" : "Bearer 2")
        }
        keeper.onRefused = { refusals += 1 }
        func reject(_ sent: String) {
            keeper.tileWasRefused(OwnTileRefusal(.unauthorized, url: Self.ownTile, sentAuthorization: sent))
        }
        keeper.keep(true)
        try await waitUntil { keeper.isReady }

        reject("Bearer 1")
        try await waitUntil { keeper.reloads == 1 }
        #expect(grant.current == "Bearer 2")
        #expect(asked == [nil, "Bearer 1"])

        reject("Bearer 1")
        #expect(keeper.isReady)
        #expect(grant.current == "Bearer 2")
        #expect(refusals == 0)

        reject("Bearer 2")
        #expect(refusals == 1)
        #expect(!keeper.isReady)
        #expect(grant.current == nil)
        #expect(asked.count == 2)
    }

    @Test
    func noTokenIsNoRefusalAndARetryStartsOver() async throws {
        var calls = 0
        var refused = false
        var offline = true
        let keeper = OwnTilesKeeper(api: Self.api, grant: OwnTilesAuthorization(), retryDelay: .milliseconds(1)) { _ in
            calls += 1
            return offline ? nil : Self.lease("Bearer t")
        }
        keeper.onRefused = { refused = true }

        keeper.keep(true)
        try await waitUntil { keeper.lacksToken }
        #expect(calls == OwnTilesKeeper.leaseAttempts)
        #expect(!keeper.isReady)
        #expect(!refused)

        keeper.keep(true)
        try await Task.sleep(for: .milliseconds(50))
        #expect(calls == OwnTilesKeeper.leaseAttempts)

        offline = false
        keeper.retry()
        try await waitUntil { keeper.isReady }
        #expect(!keeper.lacksToken)
        #expect(!refused)
    }

    @Test
    func anAccountChangeKeepsOwnTilesOffUntilTheCacheIsCleared() async throws {
        let grant = OwnTilesAuthorization()
        var finishClearing: (@MainActor @Sendable () -> Void)?
        let keeper = OwnTilesKeeper(api: Self.api, grant: grant, clearCache: { finishClearing = $0 }) { _ in Self.lease("Bearer t") }
        keeper.keep(true)
        try await waitUntil { keeper.isReady }

        keeper.accountDidChange()
        #expect(!keeper.isReady)
        #expect(grant.current == nil)
        keeper.keep(true)
        try await Task.sleep(for: .milliseconds(50))
        #expect(!keeper.isReady)
        #expect(grant.current == nil)

        let reloads = keeper.reloads
        let finish = try #require(finishClearing)
        finish()
        try await waitUntil { keeper.isReady }
        #expect(keeper.reloads == reloads + 1)
        #expect(grant.current == "Bearer t")
    }
}
