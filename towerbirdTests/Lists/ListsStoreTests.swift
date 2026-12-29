import Foundation
import Testing
@testable import towerbird

@MainActor
struct ListsStoreTests {
    private static func store(answer: @escaping StubURLProtocol.RequestHandler) throws -> ListsStore {
        let server = try Server.parse("lists-store-\(UUID().uuidString.lowercased()).invalid").get()
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600)))
        let api = APIClient(tokens: tokens, server: server, configuration: StubURLProtocol.configuration(for: server, handler: answer))
        let auth = AuthManager(tokens: tokens, api: api, server: server)
        let service = TowerbirdService(api: api)
        let records = RecordCache(service: service, auth: auth, catalog: .signedOut(on: server))
        return ListsStore(service: service, records: records, auth: auth)
    }

    private nonisolated static func list(_ id: String, stationIDs: [Int] = []) -> String {
        #"{"id":"\#(id)","name":"\#(id)","isPublic":false,"items":{"stationIds":\#(stationIDs)}}"#
    }

    @Test
    func aStationAddedWhileTheItemsLoadIsNotLostToTheOlderAnswer() async throws {
        let isReading = SwitchingAccounts.Switch()
        let released = DispatchSemaphore(value: 0)
        let lists = try Self.store { request, _ in
            guard request.httpMethod == "GET" else { return (200, "{}") }
            let isFirstRead = !isReading.isOn
            if isFirstRead {
                isReading.isOn = true
                released.wait()
            }
            return (200, #"{"data":\#(Self.list("a", stationIDs: isFirstRead ? [1] : [1, 2]))}"#)
        }

        let loading = Task { try await lists.loadItemIDs(of: "a") }
        try await waitUntil { isReading.isOn }
        try await lists.setListed(true, for: .database(2), inList: "a")
        released.signal()
        try await loading.value

        #expect(lists.itemIDs["a"]?.stations == [1, 2])
    }

    @Test
    func deletingSeveralListsBringsBackOnlyTheOnesTheServerKept() async throws {
        let lists = try Self.store { request, _ in
            if request.httpMethod == "DELETE" { return request.url?.lastPathComponent == "b" ? (500, "{}") : (200, "{}") }
            return (200, #"{"data":[\#(["a", "b", "c"].map { Self.list($0) }.joined(separator: ","))]}"#)
        }
        try await lists.loadLists()
        let doomed = try #require(lists.all?.prefix(2))

        await #expect(throws: APIError.self) { try await lists.delete(Array(doomed)) }

        #expect(lists.all?.map(\.id) == ["b", "c"])
    }
}
