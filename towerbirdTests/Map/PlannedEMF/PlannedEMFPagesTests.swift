import Foundation
import Synchronization
import Testing
@testable import towerbird

struct PlannedEMFPagesTests {
    private struct Asked: Equatable, Sendable {
        let offset: Int
        let wantsTotal: Bool
    }

    private final class Backend: Sendable {
        private let total: Int
        private let requests = Mutex<[Asked]>([])

        init(total: Int) { self.total = total }

        var asked: [Asked] { requests.withLock { $0 }.sorted { $0.offset < $1.offset } }

        func answer(_ request: URLRequest) -> StubURLProtocol.Answer {
            let offset = request.url?.queryValue("offset").flatMap(Int.init) ?? 0
            let wantsTotal = request.url?.queryValue("includeTotal") != nil
            requests.withLock { $0.append(Asked(offset: offset, wantsTotal: wantsTotal)) }
            // This page answers last, so they arrive out of order
            if offset == TowerbirdService.plannedEMFPageSize { Thread.sleep(forTimeInterval: 0.1) }
            let paging = wantsTotal ? #","paging":{"total":\#(total)}"# : ""
            return (200, #"{"data":[{"siteId":"\#(offset)","location":{"latitude":50.1,"longitude":19.9}}]\#(paging)}"#)
        }
    }

    private static func plannedEMF(_ host: String, answer: @escaping @Sendable (URLRequest) -> StubURLProtocol.Answer) async throws -> (rows: [PlannedEMFMeasurement], total: Int?) {
        let server = try Server.parse(host).get()
        let configuration = StubURLProtocol.configuration(for: server) { request, _ in answer(request) }
        let api = APIClient(tokens: TokenStore(server: server, stored: nil), server: server, configuration: configuration)
        return try await TowerbirdService(api: api).plannedEMF(bbox: BBox(west: 19, south: 50, east: 20, north: 51), operatorIDs: [])
    }

    @Test
    func everyPageIsReadAndTheRowsKeepTheServersOrder() async throws {
        let backend = Backend(total: 2500)
        let result = try await Self.plannedEMF("planned-emf-pages-tests.invalid") { backend.answer($0) }

        #expect(result.rows.map(\.siteId) == ["0", "1000", "2000"])
        #expect(result.total == 2500)
        #expect(backend.asked == [Asked(offset: 0, wantsTotal: true), Asked(offset: 1000, wantsTotal: false), Asked(offset: 2000, wantsTotal: false)])
    }

    @Test
    func aCrowdedAreaStopsAtTheMostPagesAndStillTellsTheTotal() async throws {
        let backend = Backend(total: 50_000)
        let result = try await Self.plannedEMF("planned-emf-cap-tests.invalid") { backend.answer($0) }

        #expect(backend.asked.map(\.offset) == (0..<TowerbirdService.plannedEMFMaxPages).map { $0 * TowerbirdService.plannedEMFPageSize })
        #expect(result.total == 50_000)
    }

    @Test
    func countriesHiddenFromTheAccountGiveNoRowsInsteadOfAnError() async throws {
        let result = try await Self.plannedEMF("planned-emf-hidden-tests.invalid") { _ in (404, "{}") }

        #expect(result.rows.isEmpty)
        #expect(result.total == nil)
    }
}
