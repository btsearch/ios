import Foundation
import Testing
@testable import towerbird

struct StructureTypeTests {
    @Test func aKeptStructureTypeIsStoredAsItsBareName() throws {
        let stored = try JSONEncoder().encode(StructureType(rawValue: "mast"))
        #expect(String(decoding: stored, as: UTF8.self) == #""mast""#)
        #expect(try JSONDecoder().decode(StructureType.self, from: stored) == StructureType(rawValue: "mast"))
    }
}
