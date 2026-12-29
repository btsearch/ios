import Foundation
import Testing
@testable import towerbird

@MainActor
struct EstimatedSitesStoreTests {
    private static let visible = BBox(west: 21, south: 52, east: 21.1, north: 52.1)

    private static func site(_ id: Int, operatorID: Int = 1, isPublic: Bool = true, isMine: Bool = false, latitude: Double = 52.05, placement: EstimatedSite.Placement? = nil) -> EstimatedSite {
        .fixture(id: id, operatorID: operatorID, latitude: latitude, longitude: 21.05, placement: placement, isPublic: isPublic, isMine: isMine)
    }

    private static func page(_ sites: [EstimatedSite]) -> EstimatedSitesPage {
        EstimatedSitesPage(sites: sites, returned: sites.count, total: sites.count)
    }

    private static func store(mine: @escaping EstimatedSitesStore.Fetch) throws -> EstimatedSitesStore {
        EstimatedSitesStore(catalog: try makeCatalog([:]), everyone: { _ in Self.page([Self.site(1, isPublic: true, isMine: false)]) }, mine: mine)
    }

    @Test
    func aForbiddenOwnListIsARefusalAndOtherFailuresAreNot() async throws {
        var refusals = 0
        let forbidden = try Self.store { _ in throw APIError.http(status: 403, code: "FORBIDDEN", message: .init(text: nil, host: "h")) }
        forbidden.onOwnDataRefused = { refusals += 1 }
        forbidden.update(Self.visible, includesMine: true, after: .zero)
        try await waitUntil { refusals > 0 && !forbidden.rings.isEmpty }

        #expect(refusals == 1)
        #expect(!forbidden.isFailed)
        #expect(forbidden.rings.map(\.id) == [1])

        let broken = try Self.store { _ in throw APIError.http(status: 500, code: nil, message: .init(text: nil, host: "h")) }
        broken.onOwnDataRefused = { refusals += 1 }
        broken.update(Self.visible, includesMine: true, after: .zero)
        try await waitUntil { broken.isFailed }

        #expect(refusals == 1)
    }

    @Test
    func anAccountChangeDropsTheOwnSitesEvenAnOpenOne() async throws {
        let store = try Self.store { _ in Self.page([Self.site(2, isPublic: false, isMine: true)]) }
        store.update(Self.visible, includesMine: true, after: .zero)
        try await waitUntil { store.site(2) != nil && store.site(1) != nil }
        store.hold(2)
        store.cover(2)

        store.accountDidChange()

        #expect(store.site(2) == nil)
        #expect(store.site(1) != nil)
        #expect(store.rings.map(\.id) == [1])
    }

    @Test
    func anAccountChangePutsEveryonesVersionInPlaceOfTheOwnOne() async throws {
        let store = try Self.store { _ in Self.page([Self.site(1, isPublic: true, isMine: true), Self.site(3, isPublic: true, isMine: true)]) }
        store.update(Self.visible, includesMine: true, after: .zero)
        try await waitUntil { store.site(1)?.isMine == true && store.site(3) != nil }
        store.hold(3)
        store.cover(1)
        #expect(store.site(1)?.isMine == true)

        store.accountDidChange()

        #expect(store.site(1)?.isMine == false)
        #expect(store.covered.allSatisfy { !$0.isMine })
        #expect(store.site(3) == nil)
    }

    @Test
    func anOpenPointHasTheOperatorsTheFilterDrawsAndKeepsThem() async throws {
        let store = EstimatedSitesStore(catalog: try makeCatalog([:])) { _ in Self.page([Self.site(1), Self.site(2, operatorID: 2)]) } mine: { _ in Self.page([]) }
        store.update(Self.visible, includesMine: false, after: .zero)
        try await waitUntil { !store.rings.isEmpty }
        store.setFilter(EstimatedSiteFilter(operatorIDs: [2]))
        #expect(store.rings.map(\.id) == [2])

        store.hold(2)
        #expect(store.point(ofSite: 2)?.stations.map(\.operatorID) == [2])
        store.setFilter(EstimatedSiteFilter())
        #expect(store.point(ofSite: 2)?.stations.map(\.operatorID) == [1, 2])
        store.setFilter(EstimatedSiteFilter(operatorIDs: [2]))
        #expect(store.rings.map(\.id) == [1])
        store.release()
        #expect(store.rings.map(\.id) == [2])
    }

    @Test
    func anAccountChangeReportsTheOpenPointWithoutTheOwnSites() async throws {
        let store = try Self.store { _ in Self.page([Self.site(2, isPublic: false, isMine: true)]) }
        store.update(Self.visible, includesMine: true, after: .zero)
        try await waitUntil { store.site(2) != nil && store.site(1) != nil }
        store.hold(1)
        var reported: [Int] = []
        store.onHeldChange = { reported = store.point(ofSite: 1)?.sites.map(\.id) ?? [] }

        store.accountDidChange()

        #expect(reported == [1])
    }

    @Test
    func aSiteThatMovesLeavesTheOpenPoint() async throws {
        var latitude = 52.05
        let store = EstimatedSitesStore(catalog: try makeCatalog([:])) { _ in Self.page([Self.site(1), Self.site(2, operatorID: 2, latitude: latitude)]) } mine: { _ in Self.page([]) }
        store.update(Self.visible, includesMine: false, after: .zero)
        try await waitUntil { store.site(2) != nil }
        store.hold(1)
        #expect(store.point(ofSite: 1)?.stations.count == 2)

        latitude = 52.09
        store.update(BBox(west: 23, south: 52, east: 23.1, north: 52.1), includesMine: false, after: .zero)
        try await waitUntil { store.site(2)?.latitude == 52.09 }

        #expect(store.point(ofSite: 1)?.sites.map(\.id) == [1])
    }

    @Test
    func theCircleIsTheOpenStationsElseTheFirstOneOfTheSelectedPoint() async throws {
        let snapped = Self.site(1, placement: .atStation(stationID: 3, address: nil, city: nil))
        let fitted = Self.site(2, operatorID: 2, placement: .fit(radiusMeters: 350, confidence: 0.9))
        let store = EstimatedSitesStore(catalog: try makeCatalog([:])) { _ in Self.page([snapped, fitted]) } mine: { _ in Self.page([]) }
        store.update(Self.visible, includesMine: false, after: .zero)
        try await waitUntil { store.site(2) != nil }
        #expect(store.circle == nil)

        store.hold(1)
        #expect(store.circle?.radiusMeters == 350)
        store.openStation = EstimatedStation(operatorID: 1, sites: [snapped])
        #expect(store.circle == nil)
        store.openStation = nil
        #expect(store.circle?.radiusMeters == 350)
        store.release()
        #expect(store.circle == nil)
    }

    @Test
    func anOwnSiteThatArrivesLaterJoinsTheCoveredPlace() async throws {
        var mayAnswer = false
        let store = try Self.store { _ in
            while !mayAnswer { try await Task.sleep(for: .milliseconds(5)) }
            return Self.page([Self.site(2, isPublic: false, isMine: true)])
        }
        store.cover(1)
        store.update(Self.visible, includesMine: true, after: .zero)
        try await waitUntil { !store.covered.isEmpty }
        #expect(store.covered.map(\.id) == [1])

        mayAnswer = true
        try await waitUntil { store.covered.count == 2 }
        #expect(store.covered.map(\.id) == [1, 2])
    }
}
