import Testing
@testable import towerbird

struct JSONValueTests {
    @Test func aWholeNumberTooLargeForAnIntegerIsStillShown() {
        #expect(JSONValue.number(5).display == "5")
        #expect(JSONValue.number(1e20).display == "100000000000000000000")
    }
}
