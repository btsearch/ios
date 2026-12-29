import Foundation
import Testing
@testable import towerbird

@MainActor
struct AuthManagerTests {
    @Test
    func aSessionEndingRightAfterLaunchSignsTheAccountOut() async throws {
        let server = try Server.parse("auth-tests.invalid").get()
        let tokens = TokenStore(server: server)
        let auth = AuthManager(tokens: tokens, server: server)
        var changes: [AccountChange] = []
        auth.observeAccount { changes.append($0) }

        await tokens.signOut()

        #expect(changes == [.signedOut])
        #expect(!auth.isSignedIn)
    }

    @Test
    func signingOutForgetsCachedRecords() async throws {
        let server = try Server.parse("records-tests.invalid").get()
        let tokens = TokenStore(server: server)
        let api = APIClient(tokens: tokens, server: server)
        let auth = AuthManager(tokens: tokens, api: api, server: server)
        let records = RecordCache(service: TowerbirdService(api: api), auth: auth, catalog: .signedOut(on: server))
        let station = EditFixtures.station()
        records.stations.store(station, for: station.id)

        await tokens.signOut()

        #expect(records.stations.cachedValue(for: station.id) == nil)
    }

    @Test
    func onlyRefusedScopesAreGivenUpAndRememberedOnceSigningInWorks() async throws {
        var server = try Server.parse("scopes-tests.invalid").get()
        server.clientID = "custom-client"
        let scopes = SignInScopes(server: server)
        scopes.forgetRefusals()
        defer { scopes.forgetRefusals() }
        var asked: [[String]] = []
        func signIn(answering answer: @escaping (Int) -> String) async -> (failure: String?, auth: AuthManager) {
            let tokens = TokenStore(server: server, stored: nil, session: StubURLProtocol.session(for: server) { _ in (500, "{}") })
            let auth = AuthManager(tokens: tokens, server: server)
            var attempt = 0
            asked.removeAll()
            let failure = await auth.signIn { url in
                asked.append(url.queryValue("scope")?.split(separator: " ").map(String.init) ?? [])
                let state = url.queryValue("state") ?? ""
                attempt += 1
                return try #require(URL(string: OAuthConfig.redirectURI + "?state=\(state)&" + answer(attempt)))
            }
            return (failure, auth)
        }
        let everything = OAuthConfig.scopes(with: [.observations, .reporting])
        let withObservations = OAuthConfig.scopes(with: [.observations])

        #expect(await signIn { _ in "error=invalid_scope&error_description=bad" }.failure == "bad")
        #expect(asked == [everything, withObservations, OAuthConfig.scopes(with: [.reporting]), OAuthConfig.scopes])
        #expect(scopes.optional == [.observations, .reporting])

        #expect(await signIn { $0 == 1 ? "error=invalid_scope" : "error=access_denied" }.failure == nil)
        #expect(scopes.optional == [.observations, .reporting])

        _ = await signIn { $0 == 1 ? "error=invalid_scope" : "code=c" }
        #expect(scopes.optional == [.observations])
        #expect(!(await signIn { _ in "error=access_denied" }.auth.offersReporting))
        #expect(asked == [withObservations])

        _ = await signIn { $0 == 1 ? "error=invalid_scope" : "code=c" }
        #expect(scopes.optional.isEmpty)

        server.clientID = "another-client"
        #expect(SignInScopes(server: server).optional == [.observations, .reporting])
        #expect(await signIn { $0 <= 2 ? "error=invalid_scope" : "code=c" }.auth.offersReporting)
        #expect(SignInScopes(server: server).optional == [.reporting])
    }

    @Test
    func aRefusalIsForgottenOnSignOut() async throws {
        var server = try Server.parse("scopes-signout-tests.invalid").get()
        server.clientID = "custom-client"
        let scopes = SignInScopes(server: server)
        scopes.noteRefused([.observations])
        defer { scopes.forgetRefusals() }
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "a", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600)))
        let auth = AuthManager(tokens: tokens, server: server)
        #expect(!scopes.asks(for: .observations))

        await tokens.signOut()

        #expect(!auth.isSignedIn)
        #expect(scopes.asks(for: .observations))
    }

    @Test
    func signingInAgainReplacesTheAccountAndForgetsItEvenWhenTheProfileDoesNotLoad() async throws {
        var server = try Server.parse("replace-account-tests.invalid").get()
        server.clientID = "custom-client"
        let accountKey = server.storage.key(.accountID)
        SignInScopes(server: server).forgetRefusals()
        Keychain.delete(server.storage.tokensAccount)
        defer {
            Keychain.delete(server.storage.tokensAccount)
            UserDefaults.standard.removeObject(forKey: accountKey)
        }
        let session = StubURLProtocol.session(for: server) { form in
            switch form["grant_type"] {
            case "authorization_code": return (200, #"{"access_token":"a","refresh_token":"r-a","expires_in":0}"#)
            case "refresh_token": return (500, "{}")
            default: return (200, "{}")
            }
        }
        let tokens = TokenStore(server: server, stored: nil, session: session)
        let auth = AuthManager(tokens: tokens, server: server)
        var changes: [AccountChange] = []
        auth.observeAccount { changes.append($0) }
        func signIn() async -> String? {
            await auth.signIn { url in
                let state = url.queryValue("state") ?? ""
                return try #require(URL(string: OAuthConfig.redirectURI + "?state=\(state)&code=c"))
            }
        }

        #expect(await signIn() == nil)
        #expect(changes == [.signedIn(replacing: false)])
        UserDefaults.standard.set("account-a", forKey: accountKey)
        #expect(auth.accountID == "account-a")

        #expect(await signIn() == nil)
        #expect(changes == [.signedIn(replacing: false), .signedIn(replacing: true)])
        #expect(auth.isSignedIn)
        #expect(auth.accountID == nil)
    }

    @Test
    func theAccountChangeIsToldOnceTheScopesAreKnownAndBeforeTheProfileLoads() async throws {
        let accounts = try SwitchingAccounts("change-order-tests.invalid")
        var seen: [String] = []
        accounts.auth.observeAccount { [auth = accounts.auth] _ in seen.append("\(auth.me?.id ?? "nobody") \(auth.holdsObservationScope)") }

        await accounts.signIn(as: "a")
        #expect(accounts.auth.me?.id == "a")
        await accounts.signIn(as: "b")

        #expect(accounts.auth.me?.id == "b")
        #expect(seen == ["nobody true", "nobody true"])
    }

    @Test
    func onlyADifferentAccountCountsAsASwitch() async throws {
        let accounts = try SwitchingAccounts("switch-account-tests.invalid")
        var switches = 0
        accounts.auth.observeAccountSwitch { switches += 1 }

        await accounts.signIn(as: "a")
        await accounts.signIn(as: "a")
        #expect(accounts.auth.accountID == "a")
        #expect(switches == 0)

        await accounts.signIn(as: "b")
        #expect(accounts.auth.accountID == "b")
        #expect(switches == 1)

        await accounts.auth.signOut()
        await accounts.signIn(as: "a")
        #expect(switches == 1)
    }

    @Test
    func aSwitchWaitsUntilTheNewAccountIsKnown() async throws {
        let accounts = try SwitchingAccounts("late-switch-tests.invalid")
        var switches = 0
        accounts.auth.observeAccountSwitch { switches += 1 }
        await accounts.signIn(as: "a")

        accounts.losesProfiles.isOn = true
        await accounts.signIn(as: "b")
        await accounts.signIn(as: "b")
        #expect(accounts.auth.accountID == nil)
        #expect(switches == 0)

        accounts.losesProfiles.isOn = false
        await accounts.auth.refreshMe()
        #expect(accounts.auth.accountID == "b")
        #expect(switches == 1)
    }

    @Test
    func aRefusalWithAnotherSignInsStateIsNotRetried() async throws {
        var server = try Server.parse("scopes-state-tests.invalid").get()
        server.clientID = "custom-client"
        let scopes = SignInScopes(server: server)
        scopes.forgetRefusals()
        defer { scopes.forgetRefusals() }
        let tokens = TokenStore(server: server, stored: nil)
        let auth = AuthManager(tokens: tokens, server: server)
        var calls = 0

        let failure = await auth.signIn { _ in
            calls += 1
            return try #require(URL(string: OAuthConfig.redirectURI + "?state=forged&error=invalid_scope&error_description=bad"))
        }

        #expect(failure == "bad")
        #expect(calls == 1)
        #expect(scopes.optional == OptionalScopes.allCases)
    }
}
