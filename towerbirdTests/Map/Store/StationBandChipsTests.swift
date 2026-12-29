import Foundation
import Testing
@testable import towerbird

struct StationBandChipsTests {
    private let bands = [
        Band(id: 1, rat: .lte, code: "B20", number: 20, name: "LTE 800", labelMhz: 800, duplex: "fdd", variant: nil),
        Band(id: 3, rat: .nr, code: "n78", number: 78, name: "NR 3500", labelMhz: 3500, duplex: "tdd", variant: nil),
        Band(id: 4, rat: .gsm, code: nil, number: nil, name: "GSM 900", labelMhz: 900, duplex: "fdd", variant: nil),
    ]

    @Test func aBandShowsOnlyTheSectorsCarryingItAndAllShowsEvery() throws {
        let station = try JSONDecoder.api.decode(Station.self, from: Data(#"""
            {"id":1,"siteId":"1","status":"active","isConfirmed":true,
             "sectors":[{"id":1,"azimuth":0},{"id":2,"azimuth":120},{"id":3},{"id":4,"azimuth":240}],
             "cells":[{"id":1,"rat":"lte","bandId":1,"sectorId":1},{"id":2,"rat":"lte","bandId":1,"sectorId":2},
                      {"id":3,"rat":"nr","bandId":3,"sectorId":2},{"id":4,"rat":"gsm","bandId":4,"sectorId":3}]}
            """#.utf8))
        let lookup = { (id: Int?) in bands.first { $0.id == id } }

        let chips = StationBandChips.chips(for: station, lookup: lookup)
        let lte = try #require(chips.first { $0.rat == .lte }).key
        let nr = try #require(chips.first { $0.rat == .nr }).key

        #expect(chips.map(\.rat) == [.nr, .lte, .gsm])
        #expect(StationBandChips.sectors(of: station, matching: lte, lookup: lookup).map(\.id) == [1, 2])
        #expect(StationBandChips.sectors(of: station, matching: nr, lookup: lookup).map(\.id) == [2])
        #expect(StationBandChips.sectors(of: station, matching: nil, lookup: lookup).map(\.id) == [1, 2, 3, 4])
    }
}
