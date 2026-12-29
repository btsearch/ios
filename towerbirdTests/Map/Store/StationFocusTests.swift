import Testing
@testable import towerbird

struct StationFocusTests {
    private static let orange = OperatorBrand(
        Operator(id: 1, countryCode: "PL", brandId: 1, name: "Orange", shortCode: nil, sortPriority: 1, primaryPlmn: nil, conventions: nil, links: [], plmns: nil),
        brand: Brand(id: 1, name: "Orange", color: "#FF7900", logo: nil)
    )

    private static let lte800 = BandLabel.Key(rat: .lte, label: "800", code: "B20")

    @Test func theCardDrawsEveryDirectionOnceAndItsOmniSector() {
        let location = Location(id: 77, countryCode: "PL", regionId: nil, city: "Katowice", address: nil, structure: nil, latitude: 50.25, longitude: 19.05, createdAt: nil, updatedAt: nil, region: nil, stations: nil)
        let sectors = [Sector(id: 1, azimuth: 150), Sector(id: 2, azimuth: 60), Sector(id: 3, azimuth: nil), Sector(id: 4, azimuth: 60)]

        let wedges = FocusedWedges(location: location, sectors: sectors, brand: Self.orange)

        #expect(wedges.directions == [.degrees(60), .degrees(150), .omni])
    }

    @Test func aSectorAt360IsTheOmniRingNotNorth() {
        let location = Location(id: 77, countryCode: "PL", regionId: nil, city: nil, address: nil, structure: nil, latitude: 50.25, longitude: 19.05, createdAt: nil, updatedAt: nil, region: nil, stations: nil)

        let wedges = FocusedWedges(location: location, sectors: [Sector(id: 1, azimuth: 360), Sector(id: 2, azimuth: 0)], brand: Self.orange)

        #expect(wedges.directions == [.degrees(0), .omni])
    }

    @Test func aReopenedStationGetsBackTheBandItHadPicked() {
        let band = Self.lte800
        var memory = StationFocusMemory()
        memory.open(1862, at: 77, from: .pin, band: nil)
        memory.pickBand(band)

        memory.close()

        #expect(memory.focus == nil)
        #expect(memory.band(for: 1862) == band)
        #expect(memory.band(for: 1863) == nil)
    }

    @Test func openingAnotherStationForgetsTheKeptBand() {
        var memory = StationFocusMemory()
        memory.open(1862, at: 77, from: .pin, band: nil)
        memory.pickBand(Self.lte800)
        memory.close()

        memory.open(1863, at: 77, from: .locationSheet, band: nil)
        memory.close()

        #expect(memory.band(for: 1862) == nil)
    }

    @Test func pickingTheSameBandAgainShowsEveryBand() {
        var memory = StationFocusMemory()
        memory.open(1862, at: 77, from: .pin, band: nil)

        memory.pickBand(Self.lte800)
        memory.pickBand(Self.lte800)

        #expect(memory.focus?.band == nil)
    }

    @Test func onlyTheFocusedPlaceIsKeptWhenItLoads() {
        let here = Location(id: 77, countryCode: "PL", regionId: nil, city: nil, address: nil, structure: nil, latitude: 50.25, longitude: 19.05, createdAt: nil, updatedAt: nil, region: nil, stations: nil)
        let elsewhere = Location(id: 78, countryCode: "PL", regionId: nil, city: nil, address: nil, structure: nil, latitude: 50.3, longitude: 19.1, createdAt: nil, updatedAt: nil, region: nil, stations: nil)
        var memory = StationFocusMemory()
        memory.open(1862, at: 77, from: .search, band: nil)

        memory.didLoad(elsewhere)
        #expect(memory.location == nil)
        memory.didLoad(here)
        #expect(memory.location?.id == 77)
    }
}
