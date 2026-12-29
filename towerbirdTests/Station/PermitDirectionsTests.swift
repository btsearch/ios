import Testing
@testable import towerbird

struct PermitDirectionsTests {
    private func permit(
        _ id: Int,
        number: String? = nil,
        status: RegisterStatus = .inService,
        rat: Rat = .lte,
        mhz: Int? = 1800,
        variant: String? = nil,
        sectors: [Permit.PermitSector] = []
    ) -> Permit {
        Permit(
            id: id,
            number: number,
            kind: .permit,
            expiresOn: nil,
            status: status,
            createdAt: nil,
            label: Permit.Label(rat: rat, labelMhz: mhz, variant: variant, name: nil),
            sectors: sectors,
            datasets: nil
        )
    }

    private func sector(_ azimuth: Int?, height: Double?, isIndoor: Bool = false) -> Permit.PermitSector {
        Permit.PermitSector(azimuth: azimuth, antennaHeightMeters: height, antennaType: isIndoor ? "indoor" : nil)
    }

    @Test func permitsMergeIntoDirectionsWithARowPerHeight() throws {
        let directions = PermitDirection.directions(for: [
            permit(1, status: .approved, sectors: [sector(240, height: 30), sector(120, height: 30), sector(120, height: 20, isIndoor: true)]),
            permit(2, status: .inService, sectors: [sector(120, height: 30)]),
            permit(3, status: .approved, rat: .nr, mhz: 3600, sectors: [
                sector(120, height: nil), sector(120, height: 30), sector(nil, height: nil, isIndoor: true),
            ]),
        ])

        #expect(directions.map(\.azimuth) == [.degrees(120), .degrees(240), .omni])
        #expect(directions.map(\.isIndoor) == [false, false, true], "indoor only when every sector is")

        let shared = try #require(directions.first)
        #expect(shared.rows.map(\.height) == [20, 30, nil])
        let row = try #require(shared.rows.first { $0.height == 30 })
        #expect(row.bands.map(\.generation) == ["4G", "5G"])
        #expect(row.bands.map(\.isInService) == [true, false], "in service when any of its permits is")
        #expect(directions[1].rows.flatMap(\.bands).map(\.isInService) == [false])
    }

    @Test func permitsAreOrderedByTechnologyThenRailwayThenBandThenNumber() {
        let ordered = [
            permit(1, rat: .nr, mhz: 3600),
            permit(2, number: "LTE/2", mhz: 800),
            permit(3, number: "LTE/10", mhz: 800),
            permit(4, mhz: 1800),
            permit(5, mhz: nil),
            permit(6, rat: .gsm, mhz: 1800),
            permit(7, rat: .gsm, mhz: 900, variant: "railway"),
        ]

        #expect(ordered.reversed().sorted(by: PermitOrder.precedes).map(\.id) == [1, 2, 3, 4, 5, 6, 7])
    }
}
