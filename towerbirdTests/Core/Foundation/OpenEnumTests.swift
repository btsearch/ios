import Foundation
import Testing
@testable import towerbird

struct OpenEnumTests {
    private struct Holder<Value: Decodable>: Decodable {
        let value: Value
    }

    private static func decode<Value: Decodable>(_ raw: String, as type: Value.Type) throws -> Value {
        try JSONDecoder.api.decode(Holder<Value>.self, from: Data(#"{"value":"\#(raw)"}"#.utf8)).value
    }

    @Test
    func aValueThisVersionDoesNotKnowIsOther() throws {
        #expect(try Self.decode("6g", as: Rat.self) == .other)
        #expect(try Self.decode("demolished", as: StationStatus.self) == .other)
        #expect(try Self.decode("moved", as: Submission.Action.self) == .other)
        #expect(try Self.decode("stationRenamed", as: AppNotification.Kind.self) == .other)
        #expect(try Self.decode("revoked", as: RegisterStatus.self) == .other)
    }

    @Test
    func knownValuesKeepTheirCase() throws {
        #expect(try Self.decode("nr", as: Rat.self) == .nr)
        #expect(try Self.decode("awaitingCells", as: StationStatus.self) == .awaitingCells)
        #expect(try Self.decode("officialPermitsChanged", as: AppNotification.Kind.self) == .officialPermitsChanged)
        #expect(try Self.decode("import", as: HistoryItem.Source.self) == .imported)
    }
}
