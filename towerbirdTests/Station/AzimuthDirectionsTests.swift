import Testing
@testable import towerbird

struct AzimuthDirectionsTests {
    @Test func eachAzimuthIsOneWedgeSoItsLabelShowsOnce() {
        let sectors = [120, 240, 120, nil, nil].enumerated().map { Sector(id: $0.offset, azimuth: $0.element) }

        #expect(Azimuth.directions(of: sectors) == [.degrees(120), .degrees(240), .omni])
    }

    @Test func fullCircleIsOmniAndOutOfRangeIsLeftOut() {
        let sectors = [Sector(id: 1, azimuth: 360), Sector(id: 2, azimuth: 400), Sector(id: 3, azimuth: 0)]

        #expect(Azimuth.directions(of: sectors) == [.omni, .degrees(0)])
        #expect(Azimuth.directions(of: nil).isEmpty)
    }
}
