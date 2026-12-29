import Testing
@testable import towerbird

struct CarrierAggregationTests {
    private static let b1 = 1, b3 = 3, b20 = 20, n78 = 78

    private static func band(_ id: Int?) throws -> Band? {
        switch id {
        case b1: try decoded(Band.self, #"{"id":1,"rat":"lte","name":"LTE 2100","label":"2100","labelMhz":2100,"number":1,"code":"B1"}"#)
        case b3: try decoded(Band.self, #"{"id":3,"rat":"lte","name":"LTE 1800","label":"1800","labelMhz":1800,"number":3,"code":"B3"}"#)
        case b20: try decoded(Band.self, #"{"id":20,"rat":"lte","name":"LTE 800","label":"800","labelMhz":800,"number":20,"code":"B20"}"#)
        case n78: try decoded(Band.self, #"{"id":78,"rat":"nr","name":"NR 3500","label":"3500","labelMhz":3500,"number":78,"code":"n78"}"#)
        default: nil
        }
    }

    private static func lte(_ channel: Int, _ pci: Int, _ band: Int?, site: Int? = nil) -> String {
        #"{"role":"scell","rat":"lte","bandId":\#(json(band)),"earfcn":\#(channel),"pci":\#(pci),"observedCellId":null,"observedSiteId":\#(json(site)),"bandwidthKhz":null}"#
    }

    private static func nr(_ pci: Int) -> String {
        #"{"role":"scell","rat":"nr","bandId":78,"arfcn":640000,"pci":\#(pci),"observedCellId":null,"observedSiteId":null,"bandwidthKhz":null}"#
    }

    private static func json(_ value: Int?) -> String { value.map(String.init) ?? "null" }

    private static func set(_ primary: Int, _ samples: Int, _ carriers: String...) throws -> CarrierSet {
        try decoded(CarrierSet.self, #"{"primaryObservedCellId":\#(primary),"sampleCount":\#(samples),"personCount":1,"firstSeenOn":"2026-12-01","lastSeenOn":"2026-12-02","carriers":[\#(carriers.joined(separator: ","))]}"#)
    }

    private static func primary(channel: Int? = 1300) throws -> MeasuredCell {
        try decoded(MeasuredCell.self, MeasuredFixtures.cell(10, band: b3, cellID: 101, fields: #""observedSiteId":1,"earfcn":\#(json(channel)),"pci":5"#))
    }

    private static func station() throws -> Station {
        try StationTestFixtures.decode(StationTestFixtures.station(id: 7, cells: [
            StationTestFixtures.cell(101, "lte", band: b3, ["pci": 5, "earfcn": 1300]),
            StationTestFixtures.cell(102, "lte", band: b20, ["pci": 22, "earfcn": 6300]),
        ]))
    }

    private static func aggregation(_ sets: [CarrierSet], cell: MeasuredCell? = nil, owner: MeasuredCellOwner? = nil) throws -> CarrierAggregation? {
        let primary = try cell ?? primary()
        let neighbour = try decoded(MeasuredCell.self, MeasuredFixtures.cell(11, band: b20, fields: #""observedSiteId":1,"earfcn":6300,"pci":21"#))
        return CarrierAggregation(of: primary, in: sets, owner: try owner ?? MeasuredCellOwner(station(), measured: [primary, neighbour])) { try? band($0) }
    }

    @Test
    func theSetsOfACellAddUpByBandWithoutItsOwnChannel() throws {
        let found = try #require(try Self.aggregation([
            Self.set(10, 10, Self.nr(40), Self.lte(6300, 21, Self.b20), Self.lte(300, 598, Self.b1, site: 9), Self.lte(1300, 5, Self.b3)),
            Self.set(10, 30, Self.lte(6300, 22, Self.b20), Self.nr(40)),
            Self.set(10, 5, Self.lte(6300, 38, Self.b20)),
            Self.set(11, 900, Self.lte(6300, 99, Self.b20), Self.lte(1300, 5, Self.b3), Self.lte(300, 7, Self.b1), Self.nr(41)),
        ]))

        #expect(found.bandCount == 4)
        #expect(found.bands.map(\.label.code) == ["B20", "B1", "n78"])
        #expect(found.bands.map(\.physicalIDs) == [[22, 21], [], [40]])
        #expect(found.bands.map(\.otherStationIDs) == [[38], [598], []])
    }

    @Test
    func anotherChannelOfTheCellsOwnBandIsNoSecondBand() throws {
        #expect(try Self.aggregation([Self.set(10, 1, Self.lte(1500, 5, Self.b3))])?.bandCount == 1)
        #expect(try Self.aggregation([Self.set(10, 1, Self.lte(1300, 6, Self.b3))]) == nil)
    }

    @Test
    func aCellMeasuredWithoutItsChannelTakesItFromTheDatabase() throws {
        let sets = try [Self.set(10, 1, Self.lte(1300, 6, Self.b3))]

        #expect(try Self.aggregation(sets, cell: Self.primary(channel: nil)) == nil)
    }

    @Test
    func anEstimatedStationOnlyKnowsOtherStationsByTheirSites() throws {
        let sets = try [Self.set(10, 1, Self.lte(6300, 38, Self.b20), Self.lte(6300, 39, Self.b20, site: 2), Self.lte(6300, 40, Self.b20, site: 1))]

        let found = try #require(try Self.aggregation(sets, owner: MeasuredCellOwner(estimatedSites: [1])))

        #expect(found.bands.map(\.physicalIDs) == [[38, 40]])
        #expect(found.bands.map(\.otherStationIDs) == [[39]])
    }

    @Test
    func aCarrierOfAnUnknownTechnologyIsLeftOutAndUnknownBandsCountByChannel() throws {
        let unknown = #"{"role":"scell","rat":"6g","bandId":null,"observedSiteId":null}"#
        let found = try #require(try Self.aggregation([Self.set(10, 1, unknown, Self.lte(100, 1, nil), Self.lte(200, 2, nil))]))

        #expect(found.bandCount == 3)
        #expect(found.bands.map(\.physicalIDs) == [[1], [2]])
    }
}
