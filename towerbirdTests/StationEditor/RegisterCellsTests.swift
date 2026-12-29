import Testing
@testable import towerbird

@Suite @MainActor
struct RegisterCellsTests {
    private let catalog = EditFixtures.catalog(bands: [
        EditFixtures.band(1, "lte", code: nil, number: nil, name: "", mhz: 800, duplex: nil),
        EditFixtures.band(2, "nr", code: nil, number: nil, name: "", mhz: 3500, duplex: nil),
        EditFixtures.band(3, "nr", code: nil, number: nil, name: "", mhz: 3500, duplex: nil),
        EditFixtures.band(4, "gsm", code: "P-GSM900", number: nil, name: "", mhz: 900, duplex: nil),
        EditFixtures.band(5, "gsm", code: nil, number: nil, name: "", mhz: 900, duplex: nil, variant: "railway"),
        EditFixtures.band(6, "gsm", code: "E-GSM900", number: nil, name: "", mhz: 900, duplex: nil),
    ])

    private func permit(_ rat: String, _ mhz: Int, sectors: Int, dataset: String = "device-registry", variant: String = "commercial") -> Permit {
        EditFixtures.decode(Permit.self, [
            "id": 1,
            "kind": "permit",
            "label": ["rat": rat, "labelMhz": mhz, "variant": variant],
            "sectors": (0..<sectors).map { ["azimuth": $0 * 120] },
            "datasets": [dataset],
        ] as EditJSON)
    }

    private func cells(_ permits: [Permit]) -> [CellDraft] {
        RegisterCells.cells(for: permits, catalog: catalog, countryCode: nil, conventions: EditConventions(country: nil, operator: nil))
    }

    @Test func eachPermitBandGetsACellPerRegistrySector() {
        let cells = cells([
            permit("gsm", 900, sectors: 2, variant: "railway"),
            permit("lte", 800, sectors: 1, dataset: "permits"),
            permit("lte", 800, sectors: 3),
            permit("nr", 3500, sectors: 6, dataset: "permits"),
            permit("umts", 2100, sectors: 3),
            permit("cdma", 420, sectors: 3),
        ])

        #expect(cells.map(\.rat) == [.nr, .nr, .lte, .lte, .lte, .gsm, .gsm])
        #expect(cells.map(\.bandID) == [nil, nil, 1, 1, 1, 5, 5], "two bands share the NR label")
        #expect(cells.filter { $0.rat == .nr }.allSatisfy { $0.mode == .nsa && $0.values[.gnbidLength] == "24" })
        #expect(Set(cells.map(\.id)).count == cells.count)
    }

    @Test func aGsm900PermitIsPlainGsm900WhereThePlanHasEGsmToo() {
        #expect(cells([permit("gsm", 900, sectors: 1)]).map(\.bandID) == [4])
    }
}
