import Foundation
import Synchronization
import Testing
@testable import towerbird

struct TokenStoreTests {
    @Test
    func onlyTheServersOwnOriginGetsTheToken() async throws {
        let server = try Server.parse("bts.example.org:8443").get()
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600)))
        func authorization(_ address: String) async throws -> String? {
            await tokens.authorization(for: try #require(URL(string: address)))
        }

        #expect(try await authorization("https://bts.example.org:8443/uploads/a.jpg") == "Bearer t")
        #expect(try await authorization("https://bts.example.org/uploads/a.jpg") == nil)
        #expect(try await authorization("https://bts.example.org:9443/uploads/a.jpg") == nil)
        #expect(try await authorization("http://bts.example.org:8443/uploads/a.jpg") == nil)
        #expect(try await authorization("https://cdn.example.net/a.jpg") == nil)
    }

    @Test
    func aLeaseCarriesTheTokenAndItsExpiryForTheServerAlone() async throws {
        let server = try Server.parse("lease.example.org").get()
        let expiry = Date.now.addingTimeInterval(3600)
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: expiry))
        let tile = try #require(URL(string: "https://lease.example.org/api/v2/observed/trails/mine/tilejson"))

        #expect(await tokens.authorizationLease(for: tile) == AuthorizationLease(authorization: "Bearer t", expiresAt: expiry))
        #expect(await tokens.authorizationLease(for: tile, rejecting: "Bearer older") == AuthorizationLease(authorization: "Bearer t", expiresAt: expiry))
        #expect(await tokens.authorizationLease(for: try #require(URL(string: "https://elsewhere.example.org/tiles"))) == nil)
        #expect(await TokenStore(server: server, stored: nil).authorizationLease(for: tile) == nil)
    }

    @Test
    func aSignInSavedBeforeScopesWereKeptHoldsNone() throws {
        let saved = Data(#"{"accessToken":"a","refreshToken":"r","expiresAt":0}"#.utf8)
        let tokens = try JSONDecoder().decode(OAuthTokens.self, from: saved)

        #expect(tokens.grantedScopes.isEmpty)
        #expect(TokenStore(server: Server.official, stored: tokens).startingScopes.isEmpty)
    }

    @Test
    func theGrantedScopesAreReadFromTheSpaceSeparatedList() {
        let tokens = OAuthTokens(accessToken: "a", refreshToken: nil, expiresAt: .now, scope: "openid read:observations")

        #expect(tokens.grantedScopes == ["openid", "read:observations"])
        #expect(TokenStore(server: Server.official, stored: tokens).startingScopes.contains("read:observations"))
    }

    private final class TokenLog: Sendable {
        private let tokens = Mutex<[String]>([])

        var all: [String] { tokens.withLock { $0 } }

        func append(_ token: String) {
            tokens.withLock { $0.append(token) }
        }
    }

    private final class TokenServer: Sendable {
        let refreshArrived = DispatchSemaphore(value: 0)
        let releaseRefresh = DispatchSemaphore(value: 0)
        let codeArrived = DispatchSemaphore(value: 0)
        let revokeArrived = DispatchSemaphore(value: 0)
        let releaseRevoke = DispatchSemaphore(value: 0)
        let refreshed = TokenLog()
        let revoked = TokenLog()
        let server: Server
        let session: URLSession

        init(_ host: String, losesRefreshes: Bool = false, holdsRevokes: Bool = false) throws {
            var server = try Server.parse(host).get()
            server.clientID = "custom-client"
            Keychain.delete(server.storage.tokensAccount)
            self.server = server
            session = StubURLProtocol.session(for: server) { [refreshArrived, releaseRefresh, codeArrived, revokeArrived, releaseRevoke, refreshed, revoked] form in
                switch form["grant_type"] {
                case "refresh_token":
                    if let token = form["refresh_token"] { refreshed.append(token) }
                    if losesRefreshes { return nil }
                    refreshArrived.signal()
                    releaseRefresh.wait()
                    return (200, #"{"access_token":"late","refresh_token":"r-late","expires_in":3600}"#)
                case "authorization_code":
                    codeArrived.signal()
                    return (200, #"{"access_token":"new","refresh_token":"r-new","expires_in":3600}"#)
                default:
                    if let token = form["token"] { revoked.append(token) }
                    revokeArrived.signal()
                    if holdsRevokes { releaseRevoke.wait() }
                    return (200, "{}")
                }
            }
        }

        func tokens() -> TokenStore {
            TokenStore(server: server, stored: OAuthTokens(accessToken: "old", refreshToken: "r-old", expiresAt: .distantPast), session: session)
        }

        func wait(for semaphore: DispatchSemaphore) async {
            await withCheckedContinuation { continuation in
                DispatchQueue.global().async {
                    semaphore.wait()
                    continuation.resume()
                }
            }
        }

        func revocations(waitingFor count: Int) async throws -> [String] {
            for _ in 0..<200 where revoked.all.count < count {
                try await Task.sleep(for: .milliseconds(10))
            }
            return revoked.all
        }

        deinit {
            Keychain.delete(server.storage.tokensAccount)
        }
    }

    @Test
    func aNewSignInRevokesTheTokenALateRefreshLeftAndNotTheRotatedOne() async throws {
        let stub = try TokenServer("exchange-tests.invalid")
        let tokens = stub.tokens()

        let late = Task { try? await tokens.refresh() }
        await stub.wait(for: stub.refreshArrived)
        let signIn = Task { try await tokens.exchange(code: "c", verifier: "v", scopes: ["openid"]) }
        await stub.wait(for: stub.codeArrived)
        stub.releaseRefresh.signal()
        try await signIn.value
        _ = await late.value

        #expect(try await tokens.accessToken() == "new")
        #expect(try await stub.revocations(waitingFor: 1) == ["r-late"])
    }

    @Test
    func aNewSignInRevokesThePreviousTokenWhenNothingIsRefreshing() async throws {
        let stub = try TokenServer("exchange-idle-tests.invalid")
        let tokens = stub.tokens()

        try await tokens.exchange(code: "c", verifier: "v", scopes: ["openid"])

        #expect(try await tokens.accessToken() == "new")
        #expect(try await stub.revocations(waitingFor: 1) == ["r-old"])
    }

    @Test
    func signingOutRevokesTheTokenALateRefreshLeft() async throws {
        let stub = try TokenServer("signout-refresh-tests.invalid")
        let tokens = stub.tokens()

        let late = Task { try? await tokens.refresh() }
        await stub.wait(for: stub.refreshArrived)
        let signOut = Task { await tokens.signOut() }
        try await Task.sleep(for: .milliseconds(50))
        stub.releaseRefresh.signal()
        await signOut.value
        _ = await late.value

        #expect(try await stub.revocations(waitingFor: 1) == ["r-late"])
        #expect(try await tokens.accessToken() == nil)
    }

    @Test
    func nothingRefreshesWithATokenThatSignOutIsRevoking() async throws {
        let stub = try TokenServer("signout-revoke-tests.invalid", holdsRevokes: true)
        let tokens = stub.tokens()

        let signOut = Task { await tokens.signOut() }
        await stub.wait(for: stub.revokeArrived)
        let lateToken = Task { try? await tokens.accessToken() }
        let lateRefresh = Task { try? await tokens.refresh(rejecting: "old") }
        try await Task.sleep(for: .milliseconds(100))
        let refreshed = stub.refreshed.all
        stub.releaseRevoke.signal()
        stub.releaseRefresh.signal()
        stub.releaseRefresh.signal()
        await signOut.value

        #expect(refreshed.isEmpty)
        #expect(await lateToken.value == nil)
        #expect(await lateRefresh.value == nil)
        #expect(stub.revoked.all == ["r-old"])
    }

    @Test
    func aTokenARefreshMayHaveRotatedIsNotRevokedByANewSignIn() async throws {
        let stub = try TokenServer("exchange-lost-refresh-tests.invalid", losesRefreshes: true)
        let tokens = stub.tokens()

        await #expect(throws: APIError.self) { try await tokens.refresh() }
        try await tokens.exchange(code: "c", verifier: "v", scopes: ["openid"])
        await tokens.signOut()

        #expect(try await stub.revocations(waitingFor: 1) == ["r-new"])
        try await Task.sleep(for: .milliseconds(100))
        #expect(stub.revoked.all == ["r-new"])
    }

    @Test
    func aTokenARefreshMayHaveRotatedIsNotRevokedOnSignOut() async throws {
        let stub = try TokenServer("signout-lost-refresh-tests.invalid", losesRefreshes: true)
        let tokens = stub.tokens()

        await #expect(throws: APIError.self) { try await tokens.refresh() }
        await tokens.signOut()
        try await Task.sleep(for: .milliseconds(100))

        #expect(stub.revoked.all.isEmpty)
        #expect(try await tokens.accessToken() == nil)
    }

    @Test
    func aRefreshOutlivedByItsSessionHandsOverTheNewSessionsToken() async throws {
        let stub = try TokenServer("outlived-refresh-tests.invalid")
        let tokens = stub.tokens()

        let late = Task { try await tokens.refresh() }
        await stub.wait(for: stub.refreshArrived)
        await tokens.signOutLocally()
        try await tokens.exchange(code: "c", verifier: "v", scopes: ["openid"])
        stub.releaseRefresh.signal()

        #expect(try await late.value.accessToken == "new")
        #expect(try await tokens.accessToken() == "new")
    }

    @Test
    func aWrongClientIDKeepsTheSignIn() async throws {
        var server = try Server.parse("wrong-client-tests.invalid").get()
        server.clientID = "mistyped-client"
        Keychain.delete(server.storage.tokensAccount)
        defer { Keychain.delete(server.storage.tokensAccount) }
        let session = StubURLProtocol.session(for: server) { _ in (401, #"{"error":"invalid_client"}"#) }
        let stored = OAuthTokens(accessToken: "old", refreshToken: "r-old", expiresAt: .distantFuture)
        let tokens = TokenStore(server: server, stored: stored, session: session)

        await #expect(throws: APIError.notConfigured(server)) { try await tokens.refresh() }

        #expect(try await tokens.accessToken() == "old")
    }

    @Test
    func aTokenAnswerWithoutAScopeGrantsTheScopesAskedFor() async throws {
        var server = try Server.parse("omitted-scope-tests.invalid").get()
        server.clientID = "custom-client"
        Keychain.delete(server.storage.tokensAccount)
        defer { Keychain.delete(server.storage.tokensAccount) }
        let session = StubURLProtocol.session(for: server) { _ in (200, #"{"access_token":"a","refresh_token":"r","expires_in":3600}"#) }
        let tokens = TokenStore(server: server, stored: nil, session: session)

        try await tokens.exchange(code: "c", verifier: "v", scopes: OAuthConfig.scopes + OAuthConfig.observationScopes)

        #expect(await tokens.grantedScopes().isSuperset(of: OAuthConfig.observationScopes))
    }
}
