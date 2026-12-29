import Testing
@testable import towerbird

struct BandChannelsTests {
    private func band(_ rat: Rat, _ code: String?, _ mhz: Int?, duplex: String? = "fdd") -> Band {
        Band(id: 1, rat: rat, code: code, number: nil, name: code ?? "", labelMhz: mhz, duplex: duplex, variant: "commercial")
    }

    private func held(_ band: Band, _ channels: Int...) -> [Bool] {
        channels.map { BandChannels.holds($0, band: band) }
    }

    @Test func theEdgesOfABandAreItsOwn() {
        #expect(held(band(.lte, "B3", 1800), 1_199, 1_200, 1_949, 1_950) == [false, true, true, false])
        #expect(held(band(.lte, "B66", 1700), 66_435, 66_436, 67_335, 67_336) == [false, true, true, false])
        #expect(held(band(.nr, "n78", 3500), 619_999, 620_000, 653_333, 653_334) == [false, true, true, false])
        #expect(held(band(.nr, "n258", 26_000), 2_016_666, 2_016_667) == [false, true])
    }

    @Test func umtsHoldsItsAdditionalChannelsAlone() {
        #expect(held(band(.umts, "V", 850), 4_357, 1_007, 1_008, 1_087, 4_459) == [true, true, false, true, false])
        #expect(held(band(.umts, "VI", 800), 1_037, 1_062, 1_087) == [true, true, false])
    }

    @Test func overlappingNrBandsEachHoldTheSharedChannels() {
        let n77 = band(.nr, "n77", 3700)
        let n78 = band(.nr, "n78", 3500)

        #expect([n77, n78].map { BandChannels.holds(643_334, band: $0) } == [true, true])
        #expect([n77, n78].map { BandChannels.holds(660_000, band: $0) } == [true, false])
    }

    @Test func aBandWithoutACodeGoesByItsMhz() {
        #expect(held(band(.lte, nil, 1800), 1_300, 6_300) == [true, false])
        #expect(held(band(.lte, nil, 2600, duplex: "fdd"), 3_000, 38_000) == [true, false])
        #expect(held(band(.lte, nil, 2600, duplex: "tdd"), 3_000, 38_000) == [false, true])
        #expect(held(band(.lte, nil, 2600, duplex: nil), 3_000, 38_000, 300) == [true, true, false])
    }

    @Test func aBandTheServerCannotPlaceHoldsAnyChannel() {
        #expect(BandChannels.holds(6_300, band: band(.lte, nil, 0)))
        let unknownNr = band(.nr, nil, 0)
        #expect(BandChannels.holds(3_279_165, band: unknownNr))
        #expect(!BandChannels.holds(3_279_166, band: unknownNr))
    }
}
