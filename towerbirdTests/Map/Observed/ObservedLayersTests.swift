import Foundation
import Testing
@testable import towerbird

@MainActor
struct ObservedLayersTests {
    private static func layers(saving saved: @escaping (ObservedPreferences) -> Void = { _ in }) throws -> ObservedLayers {
        let server = try Server.parse("observed-layers-\(UUID().uuidString.lowercased()).invalid").get()
        let tokens = TokenStore(server: server, stored: nil)
        let auth = AuthManager(tokens: tokens, server: server)
        return ObservedLayers(catalog: .signedOut(on: server), server: server, auth: auth, preferences: ObservedPreferences(), savePreferences: saved)
    }

    private static func choice(_ siteID: Int, isMine: Bool) -> CoverageChoice {
        CoverageChoice(place: .estimatedSite(id: siteID, isMine: isMine))
    }

    @Test
    func turningTrailsOnOrEstimatedStationsOffHidesTheCoverage() throws {
        let layers = try Self.layers()

        layers.showCoverage(Self.choice(1, isMine: false))
        #expect(layers.coverage?.place.siteID == 1)
        layers.setTrailsShown(true)
        #expect(layers.coverage == nil)

        layers.showCoverage(Self.choice(1, isMine: false))
        layers.setTrailsShown(false)
        #expect(layers.coverage?.place.siteID == 1)
        layers.setEstimatedSitesShown(false)
        #expect(layers.coverage == nil)
    }

    @Test
    func aRefusalOrAnAccountChangeHidesOnlyOwnCoverage() throws {
        let layers = try Self.layers()

        layers.showCoverage(Self.choice(1, isMine: false))
        layers.ownDataWasRefused()
        #expect(layers.coverage?.place.siteID == 1)
        #expect(layers.isOwnDataRefused)

        layers.showCoverage(Self.choice(2, isMine: true))
        layers.ownDataWasRefused()
        #expect(layers.coverage == nil)

        layers.showCoverage(Self.choice(2, isMine: true))
        layers.accountDidChange()
        #expect(layers.coverage == nil)
        #expect(!layers.isOwnDataRefused)
    }

    private static func observingCatalog(on server: Server) -> Catalog {
        let configuration = StubURLProtocol.configuration(for: server) { _, _ in
            (200, #"{"data":{"isMaintenanceMode":false,"features":{"observations":true}}}"#)
        }
        let api = APIClient(tokens: TokenStore(server: server, stored: nil), server: server, configuration: configuration)
        return .signedOut(on: server, service: TowerbirdService(api: api))
    }

    private static func ownDataAccount(on server: Server) -> AuthManager {
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600), scope: "read:observations"))
        return AuthManager(tokens: tokens, server: server)
    }

    @Test
    func withoutATokenOwnLayersReadAsOffAndTheNoteShowsWithoutARefusal() async throws {
        let server = try Server.parse("observed-no-token.invalid").get()
        let catalog = Self.observingCatalog(on: server)
        await catalog.reloadSettings()
        let layers = ObservedLayers(catalog: catalog, server: server, auth: Self.ownDataAccount(on: server), preferences: ObservedPreferences(), savePreferences: { _ in })
        var lacksToken = false
        layers.lacksToken = { lacksToken }
        layers.setTrailsShown(true)
        layers.setMyTrailsShown(true)
        #expect(layers.isMyTrailsOn)
        #expect(!layers.showsRefusedNote)

        lacksToken = true
        #expect(!layers.isMyTrailsOn)
        #expect(layers.showsRefusedNote)
        #expect(!layers.isOwnDataRefused)

        layers.setTrailsShown(false)
        #expect(!layers.showsRefusedNote)
        layers.showCoverage(Self.choice(1, isMine: false))
        #expect(layers.shownCoverage?.place.siteID == 1)
        #expect(!layers.showsRefusedNote)
        layers.showCoverage(Self.choice(2, isMine: true))
        #expect(layers.shownCoverage == nil)
        #expect(layers.showsRefusedNote)

        lacksToken = false
        #expect(layers.shownCoverage?.place.siteID == 2)
        #expect(!layers.showsRefusedNote)
    }

    @Test
    func aCatalogLoadedAfterTearDownStartsNoOwnTiles() async throws {
        let server = try Server.parse("observed-teardown.invalid").get()
        let catalog = Self.observingCatalog(on: server)
        let auth = Self.ownDataAccount(on: server)
        let service = TowerbirdService(api: APIClient(tokens: TokenStore(server: server, stored: nil), server: server))
        func map() -> ObservedMap {
            let records = RecordCache(service: service, auth: auth, catalog: catalog)
            let map = ObservedMap(service: service, catalog: catalog, records: records, server: server, auth: auth, shared: SharedFilterState(), preferences: ObservedPreferences())
            map.layers.showCoverage(Self.choice(1, isMine: true))
            map.start { MapFilters() }
            return map
        }
        let closed = map()
        let open = map()
        defer { open.tearDown() }
        closed.tearDown()

        await catalog.reloadSettings()
        try await waitUntil { open.ownTiles.isReady }

        #expect(!closed.ownTiles.isReady)
    }

    @Test
    func savedPreferencesFillWhatTheyLackWithDefaults() throws {
        #expect(try JSONDecoder().decode(ObservedPreferences.self, from: Data("{}".utf8)) == ObservedPreferences())
        let partial = try JSONDecoder().decode(ObservedPreferences.self, from: Data(#"{"showsTrails":true}"#.utf8))
        #expect(partial.showsTrails)
        #expect(partial.showsEstimatedSites)
        #expect(!partial.showsMyTrails)

        var saved: [ObservedPreferences] = []
        let layers = try Self.layers { saved.append($0) }
        layers.setMyTrailsShown(true)
        layers.setMyTrailsShown(true)
        #expect(saved.map(\.showsMyTrails) == [true])
    }
}
