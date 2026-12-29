import CoreLocation
import Foundation
import Testing
@testable import towerbird

@MainActor
struct MapListModeTests {
    private static let place = CLLocationCoordinate2D(latitude: 50.24, longitude: 19.02)

    private static func mode(answer: @escaping StubURLProtocol.RequestHandler = { _, _ in nil }) throws -> MapListMode {
        let server = try Server.parse("map-list-\(UUID().uuidString.lowercased()).invalid").get()
        let tokens = TokenStore(server: server, stored: nil)
        let api = APIClient(tokens: tokens, server: server, configuration: StubURLProtocol.configuration(for: server, handler: answer))
        let auth = AuthManager(tokens: tokens, api: api, server: server)
        let service = TowerbirdService(api: api)
        let records = RecordCache(service: service, auth: auth, catalog: .signedOut(on: server))
        return MapListMode(service: service, lists: ListsStore(service: service, records: records, auth: auth))
    }

    private static func list(_ id: String) throws -> UserList {
        try decoded(UserList.self, #"{"id":"\#(id)","name":"\#(id)","isPublic":false}"#)
    }

    @Test(arguments: [true, false])
    func aListWithoutPlacesIsFramedByTheEndsOfItsLinks(isKnownToHaveNone: Bool) async throws {
        let mode = try Self.mode { request, _ in
            guard request.url?.lastPathComponent == "microwave-links" else { return (200, #"{"data":[]}"#) }
            return (200, #"{"data":[{"id":1,"sourceKey":"uke","permit":{},"frequencyMhz":18000,"tx":{"latitude":50.1,"longitude":19},"rx":{"latitude":50.2,"longitude":19}}]}"#)
        }
        let list = try Self.list("a")
        var framed: [Double] = []

        mode.show(list)
        mode.frame(list, coordinates: isKnownToHaveNone ? .placesHaveNone : .unknown, after: .zero) { framed = $0.map(\.latitude) }

        try await waitUntil { framed == [50.1, 50.2] }
    }

    @Test(arguments: [true, false])
    func placesAreFramedWhenOnlyOneOfTheirRequestsFails(registerFails: Bool) async throws {
        let mode = try Self.mode { request, _ in
            guard let url = request.url, url.lastPathComponent == "locations" else { return nil }
            let isRegister = url.pathComponents.contains("official")
            guard isRegister != registerFails else { return (500, "{}") }
            return (200, #"{"data":[{"id":1,"latitude":\#(isRegister ? 51 : 50),"longitude":19}]}"#)
        }
        let list = try Self.list("a")
        var framed: [Double] = []

        mode.show(list)
        mode.frame(list, coordinates: .unknown, after: .zero) { framed = $0.map(\.latitude) }

        try await waitUntil { framed == [registerFails ? 50 : 51] }
    }

    @Test(arguments: [true, false])
    func aListLeftBeforeItsFrameIsDueDoesNotMoveTheMap(opensAnother: Bool) async throws {
        let mode = try Self.mode()
        let list = try Self.list("a")
        var isFramed = false

        mode.show(list)
        mode.frame(list, coordinates: .known([Self.place]), after: .milliseconds(50)) { _ in isFramed = true }
        if opensAnother {
            mode.show(try Self.list("b"))
        } else {
            #expect(mode.exit())
        }
        try await Task.sleep(for: .milliseconds(200))

        #expect(!isFramed)
    }
}
