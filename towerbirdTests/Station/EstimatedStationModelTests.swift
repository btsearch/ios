import Foundation
import Synchronization
import Testing
@testable import towerbird

@MainActor
struct EstimatedStationModelTests {
    private final class Backend: Sendable {
        private let answers = Mutex<[String: StubURLProtocol.Answer]>([:])

        func set(_ path: String, _ answer: StubURLProtocol.Answer) { answers.withLock { $0[path] = answer } }

        func answer(_ request: URLRequest) -> StubURLProtocol.Answer {
            let path = request.url?.lastPathComponent ?? ""
            if let answer = answers.withLock({ $0[path] }) { return answer }
            return ["sites", "cells"].contains(path) ? (200, #"{"data":[]}"#) : (404, "{}")
        }
    }

    private struct App {
        let backend = Backend()
        let service: TowerbirdService
        let catalog: Catalog
        let records: RecordCache

        @MainActor
        init(_ host: String) throws {
            let server = try Server.parse(host).get()
            let configuration = StubURLProtocol.configuration(for: server) { [backend] request, _ in backend.answer(request) }
            let tokens = TokenStore(server: server, stored: nil)
            let api = APIClient(tokens: tokens, server: server, configuration: configuration)
            let auth = AuthManager(tokens: tokens, api: api, server: server)
            service = TowerbirdService(api: api)
            catalog = Catalog(server: server, service: service, auth: auth)
            records = RecordCache(service: service, auth: auth, catalog: catalog)
        }

        @MainActor
        func load(_ model: EstimatedStationModel) async {
            await model.load(service: service, catalog: catalog, records: records)
        }

        @MainActor
        func reload(_ model: EstimatedStationModel) async {
            await model.reload(service: service, catalog: catalog, records: records, signedIn: false)
        }
    }

    private static func json(_ id: Int, enbid: Int = 100, latitude: Double = 52, isPublic: Bool = true, replacedBy: [Int]? = nil) -> String {
        """
        {"id":\(id),"node":"enb","enbid":\(enbid),"operatorId":1,"guestOperatorIds":[],"latitude":\(latitude),"longitude":21.0,
         "status":"\(replacedBy == nil ? "unmatched" : "replaced")","isPublic":\(isPublic),"replacedByObservedSiteIds":\(replacedBy ?? [])}
        """
    }

    private static func one(_ site: String) -> StubURLProtocol.Answer { (200, #"{"data":\#(site)}"#) }

    private static func list(_ sites: [String]) -> StubURLProtocol.Answer { (200, #"{"data":[\#(sites.joined(separator: ","))]}"#) }

    private static func point(_ sites: [String], of id: Int, isMine: Bool = false) throws -> EstimatedPoint {
        let records = try decoded([ObservedSiteRecord].self, "[" + sites.joined(separator: ",") + "]")
        return try #require(records.compactMap { $0.site(isMine: isMine) }.point(ofSite: id))
    }

    private static func shownSites(_ model: EstimatedStationModel) -> Set<Int>? {
        guard case let .shown(_, station) = model.record.value else { return nil }
        return station.siteIDs
    }

    private static func splitSites(_ model: EstimatedStationModel) -> [Int]? {
        guard case let .split(stations, _) = model.record.value else { return nil }
        return stations.map(\.id)
    }

    @Test
    func aStationOpenedByItsIDFindsTheOthersAtItsPointAndItsCells() async throws {
        let app = try App("estimated-open-tests.invalid")
        app.backend.set("1", Self.one(Self.json(1)))
        app.backend.set("sites", Self.list([Self.json(2, enbid: 200), Self.json(3, enbid: 300, latitude: 52.01)]))
        app.backend.set("cells", (200, MeasuredFixtures.page([MeasuredFixtures.cell(8)])))
        let model = EstimatedStationModel(siteID: 1, cached: nil)
        #expect(model.record.isLoading)

        await app.load(model)

        #expect(Self.shownSites(model) == [1, 2])
        #expect(model.cells.value?.map(\.id) == [8])
    }

    @Test
    func aReplacedSiteShowsItsOnlySuccessorAndListsSeveral() async throws {
        let app = try App("estimated-replaced-tests.invalid")
        app.backend.set("1", Self.one(Self.json(1, replacedBy: [2])))
        app.backend.set("2", Self.one(Self.json(2)))
        app.backend.set("3", Self.one(Self.json(3, replacedBy: [2, 4])))
        app.backend.set("4", Self.one(Self.json(4, latitude: 52.02)))
        let followed = EstimatedStationModel(siteID: 1, cached: nil)
        let split = EstimatedStationModel(siteID: 3, cached: nil)

        await app.load(followed)
        await app.load(split)

        #expect(followed.siteID == 2)
        #expect(Self.shownSites(followed) == [2])
        #expect(split.siteID == 3)
        #expect(Self.splitSites(split) == [2, 4])
    }

    @Test
    func aChainOfReplacementsEndsAtTheLiveSiteAndACycleEndsGone() async throws {
        let app = try App("estimated-chain-tests.invalid")
        app.backend.set("1", Self.one(Self.json(1, replacedBy: [2])))
        app.backend.set("2", Self.one(Self.json(2, replacedBy: [1, 3])))
        app.backend.set("3", Self.one(Self.json(3)))
        app.backend.set("4", Self.one(Self.json(4, replacedBy: [5])))
        app.backend.set("5", Self.one(Self.json(5, replacedBy: [4])))
        let chained = EstimatedStationModel(siteID: 1, cached: nil)
        let circular = EstimatedStationModel(siteID: 4, cached: nil)

        await app.load(chained)
        await app.load(circular)

        #expect(chained.siteID == 3)
        #expect(Self.shownSites(chained) == [3])
        #expect(circular.record == .loaded(.gone))
    }

    @Test
    func aSiteThatIsGoneIsFoundAgainByItsOperatorAndNumber() async throws {
        let app = try App("estimated-found-tests.invalid")
        app.backend.set("sites", Self.list([Self.json(1), Self.json(5, latitude: 52.05), Self.json(6, enbid: 200)]))
        let model = EstimatedStationModel(siteID: 1, cached: try Self.point([Self.json(1)], of: 1))

        await app.load(model)

        #expect(model.siteID == 5)
        #expect(Self.shownSites(model) == [5])
    }

    @Test
    func aSiteWithoutASuccessorIsGoneAlsoWhenOthersStandThere() async throws {
        let app = try App("estimated-gone-tests.invalid")
        app.backend.set("sites", Self.list([Self.json(1), Self.json(6, enbid: 200)]))
        let known = EstimatedStationModel(siteID: 1, cached: try Self.point([Self.json(1), Self.json(6, enbid: 200)], of: 1))
        let unknown = EstimatedStationModel(siteID: 9, cached: nil)

        await app.load(known)
        await app.load(unknown)

        #expect(known.record == .loaded(.gone))
        #expect(unknown.record == .loaded(.gone))
    }

    @Test
    func aStationThatIsGoneIsAskedForAgainOnlyOnReload() async throws {
        let app = try App("estimated-remembered-tests.invalid")
        await app.load(EstimatedStationModel(siteID: 1, cached: nil))
        app.backend.set("1", Self.one(Self.json(1)))
        let reopened = EstimatedStationModel(siteID: 1, cached: nil)

        await app.load(reopened)
        #expect(reopened.record == .loaded(.gone))

        await app.reload(reopened)
        #expect(Self.shownSites(reopened) == [1])
    }

    @Test
    func aReloadAsksForTheCarrierSetsAgain() async throws {
        let app = try App("estimated-carriers-tests.invalid")
        app.backend.set("1", Self.one(Self.json(1)))
        app.backend.set("carrier-sets", (200, #"{"data":[]}"#))
        let model = EstimatedStationModel(siteID: 1, cached: nil)
        await app.load(model)
        #expect(try await app.records.carrierSets.value(for: .sites([1])).isEmpty)
        app.backend.set("carrier-sets", (200, #"{"data":[{"primaryObservedCellId":8,"sampleCount":1,"carriers":[]}]}"#))

        await app.reload(model)

        #expect(try await app.records.carrierSets.value(for: .sites([1])).map(\.primaryObservedCellId) == [8])
    }

    @Test
    func aReloadThatFindsMoreSitesAsksForTheirCellsAgain() async throws {
        let app = try App("estimated-more-sites-tests.invalid")
        app.backend.set("1", Self.one(Self.json(1)))
        app.backend.set("cells", (200, MeasuredFixtures.page([MeasuredFixtures.cell(8)])))
        let model = EstimatedStationModel(siteID: 1, cached: nil)
        await app.load(model)
        _ = try await app.records.measuredCells.value(for: .sites([1, 2]))
        app.backend.set("sites", Self.list([Self.json(2, enbid: 200)]))
        app.backend.set("cells", (200, MeasuredFixtures.page([MeasuredFixtures.cell(9)])))

        await app.reload(model)

        #expect(Self.shownSites(model) == [1, 2])
        #expect(model.cells.value?.map(\.id) == [9])
    }

    @Test
    func anOwnPublicStationOpenedByItsIDIsKnownAsOwn() async throws {
        let site = Self.json(1)
        let accounts = try SwitchingAccounts("estimated-own-tests.invalid") { request, _ in
            switch request.url?.lastPathComponent {
            case "1": (200, #"{"data":\#(site)}"#)
            case "sites", "mine": (200, #"{"data":[\#(site)]}"#)
            default: (200, #"{"data":[]}"#)
            }
        }
        let catalog = try Catalog.signedOut(on: Server.parse("estimated-own-catalog.invalid").get())
        let records = RecordCache(service: accounts.service, auth: accounts.auth, catalog: catalog)
        await accounts.signIn(as: "a")
        let model = EstimatedStationModel(siteID: 1, cached: nil)

        await model.load(service: accounts.service, catalog: catalog, records: records)

        guard case let .shown(_, station) = model.record.value else {
            Issue.record("The station isn't shown")
            return
        }
        #expect(station.isMine)
    }

    @Test
    func aFailureKeepsWhatIsShown() async throws {
        let app = try App("estimated-failure-tests.invalid")
        app.backend.set("1", Self.one(Self.json(1)))
        app.backend.set("cells", (200, MeasuredFixtures.page([MeasuredFixtures.cell(8)])))
        let model = EstimatedStationModel(siteID: 1, cached: nil)
        await app.load(model)
        app.backend.set("1", (500, "{}"))
        app.backend.set("cells", (500, "{}"))

        await app.reload(model)

        #expect(Self.shownSites(model) == [1])
        #expect(model.cells.value?.map(\.id) == [8])
        #expect(model.actionError != nil)
        #expect(!model.isSwitchedOff)

        let unknown = EstimatedStationModel(siteID: 1, cached: nil)
        await app.load(unknown)
        #expect(unknown.record.failureMessage != nil)
    }

    @Test
    func measurementsSwitchedOffCloseThePage() async throws {
        let app = try App("estimated-off-tests.invalid")
        app.backend.set("1", (403, #"{"errors":[{"code":"FEATURE_DISABLED"}]}"#))
        let model = EstimatedStationModel(siteID: 1, cached: try Self.point([Self.json(1)], of: 1))

        await app.load(model)

        #expect(model.isSwitchedOff)
    }

    @Test
    func anAnswerFromBeforeSigningOutIsNotShown() async throws {
        let released = DispatchSemaphore(value: 0)
        let isAsked = SwitchingAccounts.Switch()
        let isSignedOut = SwitchingAccounts.Switch()
        let own = Self.json(1, isPublic: false)
        let accounts = try SwitchingAccounts("estimated-late-tests.invalid") { request, _ in
            switch request.url?.lastPathComponent {
            case "1": return isSignedOut.isOn ? (404, "{}") : (200, #"{"data":\#(own)}"#)
            case "sites" where !isSignedOut.isOn:
                isAsked.isOn = true
                released.wait()
                return (200, #"{"data":[]}"#)
            default: return (200, #"{"data":[]}"#)
            }
        }
        let catalog = try Catalog.signedOut(on: Server.parse("estimated-late-catalog.invalid").get())
        let records = RecordCache(service: accounts.service, auth: accounts.auth, catalog: catalog)
        await accounts.signIn(as: "a")
        let model = EstimatedStationModel(siteID: 1, cached: nil)

        let loading = Task { await model.load(service: accounts.service, catalog: catalog, records: records) }
        try await waitUntil { isAsked.isOn }
        isSignedOut.isOn = true
        await accounts.auth.signOut()
        try await waitUntil { model.record == .loaded(.gone) }
        released.signal()
        await loading.value

        #expect(isAsked.isOn)
        #expect(model.record == .loaded(.gone))
    }

    @Test
    func signingOutKeepsOnlyWhatEveryoneSeesAlsoWhenTheReloadFails() async throws {
        let accounts = try SwitchingAccounts("estimated-account-tests.invalid") { _, _ in (500, "{}") }
        let catalog = try Catalog.signedOut(on: Server.parse("estimated-account-catalog.invalid").get())
        let records = RecordCache(service: accounts.service, auth: accounts.auth, catalog: catalog)
        await accounts.signIn(as: "a")
        let own = [Self.json(1), Self.json(2, enbid: 200, isPublic: false)]
        let model = EstimatedStationModel(siteID: 1, cached: try Self.point(own, of: 1, isMine: true))
        await model.load(service: accounts.service, catalog: catalog, records: records)
        #expect(Self.shownSites(model) == [1, 2])

        await accounts.auth.signOut()
        try await waitUntil { Self.shownSites(model) == [1] && model.cells.failureMessage != nil }

        guard case let .shown(_, station) = model.record.value else {
            Issue.record("The public station is gone")
            return
        }
        #expect(station.siteIDs == [1])
        #expect(!station.isMine)
    }
}
