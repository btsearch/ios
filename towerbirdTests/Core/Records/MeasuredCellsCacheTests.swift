import Foundation
import Synchronization
import Testing
@testable import towerbird

@MainActor
struct MeasuredCellsCacheTests {
    private final class Requests: Sendable {
        private let seen = Mutex<[URLRequest]>([])

        var all: [URLRequest] { seen.withLock { $0 } }

        func add(_ request: URLRequest) { seen.withLock { $0.append(request) } }

        func values(_ name: String) -> [String?] {
            all.map { $0.url?.queryValue(name) }
        }
    }

    private static func records(
        _ host: String,
        scope: String? = nil,
        settings: String? = nil,
        answer: @escaping @Sendable (URLRequest) -> StubURLProtocol.Answer
    ) async throws -> RecordCache {
        let server = try Server.parse(host).get()
        let configuration = StubURLProtocol.configuration(for: server) { request, _ in
            request.url?.lastPathComponent == "settings" ? (200, settings ?? "{}") : answer(request)
        }
        let stored = scope.map { OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600), scope: $0) }
        let tokens = TokenStore(server: server, stored: stored)
        let api = APIClient(tokens: tokens, server: server, configuration: configuration)
        let service = TowerbirdService(api: api)
        let auth = AuthManager(tokens: tokens, api: api, server: server)
        let catalog = Catalog(server: server, service: service, auth: auth)
        if settings != nil { await catalog.reloadSettings() }
        return RecordCache(service: service, auth: auth, catalog: catalog)
    }

    @Test
    func manyStationsAreAskedForInBatchesAndEveryPageIsRead() async throws {
        let requests = Requests()
        let records = try await Self.records("measured-pages-tests.invalid") { request in
            requests.add(request)
            return switch requests.all.count {
            case 1: (200, MeasuredFixtures.page([MeasuredFixtures.cell(1), MeasuredFixtures.cell(2, rat: "6g")], next: "c2"))
            case 2: (200, MeasuredFixtures.page([MeasuredFixtures.cell(3)]))
            default: (200, MeasuredFixtures.page([MeasuredFixtures.cell(3), MeasuredFixtures.cell(4)]))
            }
        }

        let cells = try await records.measuredCells.value(for: .stations((1...101).reversed()))

        #expect(cells.map(\.id) == [1, 3, 4])
        let firstBatch = (1...100).map(String.init).joined(separator: ",")
        #expect(requests.values("matchedStationIds") == [firstBatch, firstBatch, "101"])
        #expect(requests.values("cursor") == [nil, "c2", nil])
    }

    @Test
    func aStationAndASiteWithTheSameIDAreAskedForApartAndOnce() async throws {
        let requests = Requests()
        let records = try await Self.records("measured-owners-tests.invalid") { request in
            requests.add(request)
            return (200, MeasuredFixtures.page([]))
        }

        _ = try await records.measuredCells.value(for: .stations([12, 7]))
        _ = try await records.measuredCells.value(for: .stations([7, 12, 7]))
        _ = try await records.measuredCells.value(for: .sites([7, 12]))

        #expect(requests.values("matchedStationIds") == ["7,12", nil])
        #expect(requests.values("observedSiteIds") == [nil, "7,12"])
    }

    @Test(arguments: [("read:stations", nil), ("read:stations read:observations", "Bearer t")] as [(String, String?)])
    func aSessionWithoutTheObservationScopeAsksAsAGuest(_ scope: String, _ authorization: String?) async throws {
        let requests = Requests()
        let records = try await Self.records("measured-scope-\(authorization == nil ? "guest" : "session").invalid", scope: scope) { request in
            requests.add(request)
            return (200, MeasuredFixtures.page([]))
        }

        _ = try await records.measuredCells.value(for: .stations([7]))

        #expect(requests.all.map { $0.value(forHTTPHeaderField: "Authorization") } == [authorization])
    }

    @Test
    func aLateAnswerForTheOldAccountIsAskedForAgainAsTheNewOne() async throws {
        let released = DispatchSemaphore(value: 0)
        let isAsked = SwitchingAccounts.Switch()
        let accounts = try SwitchingAccounts("measured-switch-tests.invalid") { request, account in
            guard request.url?.lastPathComponent == "cells" else { return nil }
            if account == "a" {
                isAsked.isOn = true
                released.wait()
            }
            return (200, MeasuredFixtures.page([MeasuredFixtures.cell(account == "a" ? 1 : 2)]))
        }
        let catalog = try Catalog.signedOut(on: Server.parse("measured-switch-catalog.invalid").get())
        let records = RecordCache(service: accounts.service, auth: accounts.auth, catalog: catalog)
        await accounts.signIn(as: "a")

        let loading = Task { try await records.measuredCells.value(for: .stations([7])) }
        try await waitUntil { isAsked.isOn }
        await accounts.signIn(as: "b")
        released.signal()

        #expect(try await loading.value.map(\.id) == [2])
        #expect(records.measuredCells.cachedValue(for: .stations([7]))?.map(\.id) == [2])
        await accounts.auth.signOut()
        #expect(records.measuredCells.cachedValue(for: .stations([7])) == nil)
    }

    private nonisolated static let station = #"{"data":{"id":7,"status":"active","isConfirmed":true}}"#
    private nonisolated static let observing = #"{"data":{"isMaintenanceMode":false,"features":{"observations":true}}}"#
    private nonisolated static let notObserving = #"{"data":{"isMaintenanceMode":false,"features":{"observations":false}}}"#

    @Test
    func aServerThatRefusesSightingsIsAskedAgainWithoutThem() async throws {
        let requests = Requests()
        let records = try await Self.records("sightings-refused-tests.invalid", settings: Self.observing) { request in
            requests.add(request)
            return requests.all.count == 1 ? (400, "{}") : (200, Self.station)
        }

        #expect(try await records.stations.value(for: 7).id == 7)
        #expect(requests.values("include").map { $0?.contains("sightings") } == [true, false])
    }

    @Test
    func sightingsAreNotAskedForWhileMeasurementsAreOffNorAgainAfterAnotherError() async throws {
        let requests = Requests()
        let off = try await Self.records("sightings-off-tests.invalid", settings: Self.notObserving) { request in
            requests.add(request)
            return (200, Self.station)
        }
        _ = try await off.stations.value(for: 7)
        #expect(requests.values("include").map { $0?.contains("sightings") } == [false])

        let failures = Requests()
        let failing = try await Self.records("sightings-failing-tests.invalid", settings: Self.observing) { request in
            failures.add(request)
            return (500, "{}")
        }
        await #expect(throws: APIError.self) { try await failing.stations.value(for: 7) }
        #expect(failures.all.count == 1)
    }
}
