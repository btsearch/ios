import Testing
@testable import towerbird

@MainActor
struct MapSearchLinkTests {
    private func link(_ id: Int, permit: String?) throws -> MicrowaveLink {
        let number = permit.map { "\"\($0)\"" } ?? "null"
        return try decoded(MicrowaveLink.self, #"""
        {"id":\#(id),"sourceKey":"link-\#(id)","permit":{"number":\#(number)},"frequencyMhz":23000,
         "tx":{"latitude":50.26,"longitude":19.02},"rx":{"latitude":50.3,"longitude":19.1}}
        """#)
    }

    @Test func eachPermitIsListedOnceAndLinksWithoutOneAllStay() throws {
        let found = try [link(3, permit: "B/1"), link(2, permit: "A/1"), link(1, permit: "B/1"), link(5, permit: nil), link(4, permit: nil)]

        #expect(MapSearchModel.linkHits(found).map(\.id) == [4, 5, 2, 3])
    }
}
