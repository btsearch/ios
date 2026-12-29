import Foundation
import Testing
@testable import towerbird

@MainActor
struct OwnDataAccessTests {
    private static func access(scope: String?, signedIn: Bool, on server: Server) -> OwnDataAccess {
        let stored = signedIn ? OAuthTokens(accessToken: "a", refreshToken: "r", expiresAt: .now.addingTimeInterval(3600), scope: scope) : nil
        let tokens = TokenStore(server: server, stored: stored)
        let auth = AuthManager(tokens: tokens, server: server)
        return OwnDataAccess(observationsOn: true, isSignedIn: auth.isSignedIn, holdsScope: auth.holdsObservationScope, signIn: SignInScopes(server: server))
    }

    private static func legend(_ access: OwnDataAccess) -> TrailsLegend? {
        let switches = TrailSwitches(showsTrails: true, observationsOn: access.observationsOn, mine: true, mineOffered: access.isOffered, mineAvailable: access.isAvailable)
        let plus = Operator(id: 1, countryCode: "PL", brandId: nil, name: "Plus", shortCode: nil, sortPriority: 1, primaryPlmn: nil, conventions: nil, links: [], plmns: nil)
        let scene = TrailScene(networks: [plus], picked: nil, filters: MapFilters(), countryCodes: ["PL"], bands: []) { _ in true }
        return TrailsPick.make(switches, scene: scene)?.content.legend
    }

    private static func server(_ host: String) throws -> Server {
        var server = try Server.parse(host).get()
        server.clientID = "app-client"
        SignInScopes(server: server).forgetRefusals()
        return server
    }

    @Test
    func aGuestGetsEveryonesDataAndNoOffer() throws {
        let access = Self.access(scope: nil, signedIn: false, on: try Self.server("own-guest.invalid"))
        #expect(!access.isOffered)
        #expect(!access.isAvailable)
        #expect(!access.asksToSignInAgain)
        #expect(Self.legend(access)?.myTrailsSwitch == nil)
    }

    @Test
    func anOlderSignInWithoutTheScopeIsAskedToSignInAgain() throws {
        let server = try Self.server("own-older.invalid")
        let access = Self.access(scope: "openid profile read:stations", signedIn: true, on: server)
        #expect(!access.isOffered)
        #expect(access.asksToSignInAgain)
        let legend = try #require(Self.legend(access))
        #expect(!legend.isMine)
        #expect(legend.myTrailsSwitch == nil)
        #expect(Self.access(scope: nil, signedIn: true, on: server).asksToSignInAgain)
    }

    @Test
    func noOfferWhileTheServerRefusesTheScopeOrMeasurementsAreOff() throws {
        let server = try Self.server("own-refusing.invalid")
        SignInScopes(server: server).noteRefused([.observations])
        defer { SignInScopes(server: server).forgetRefusals() }
        #expect(!Self.access(scope: "openid", signedIn: true, on: server).asksToSignInAgain)

        let other = try Self.server("own-switched-off.invalid")
        let access = Self.access(scope: "openid", signedIn: true, on: other)
        let off = OwnDataAccess(observationsOn: false, isSignedIn: access.isSignedIn, holdsScope: access.holdsScope, signIn: access.signIn)
        #expect(!off.asksToSignInAgain)
    }

    @Test
    func aSignInWithTheScopeGetsMyTrailsUntilTheServerRefusesThem() throws {
        let access = Self.access(scope: "openid read:observations", signedIn: true, on: try Self.server("own-granted.invalid"))
        #expect(access.isOffered)
        #expect(access.isAvailable)
        #expect(!access.asksToSignInAgain)
        let legend = try #require(Self.legend(access))
        #expect(legend.isMine)
        #expect(legend.myTrailsSwitch == true)

        var refused = access
        refused.isRefused = true
        #expect(refused.isOffered)
        #expect(!refused.isAvailable)
        #expect(!refused.asksToSignInAgain)
        let fallback = try #require(Self.legend(refused))
        #expect(!fallback.isMine)
        #expect(fallback.myTrailsSwitch == false)
    }
}
