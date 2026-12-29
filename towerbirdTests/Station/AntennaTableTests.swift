import Foundation
import Testing
@testable import towerbird

struct AntennaTableTests {
    private typealias Antenna = EMFAntennaReport.Antenna
    private typealias Band = EMFAntennaReport.Band

    private func antenna(
        row: Int? = nil,
        azimuth: Double? = 120,
        height: Double = 30,
        eirp: Double? = nil,
        bands: [Band] = [],
        model: String? = "AAU",
        manufacturer: String? = nil
    ) -> Antenna {
        Antenna(rowNumber: row, model: model, manufacturer: manufacturer, heightMeters: height, azimuth: azimuth, totalEirpWatts: eirp, bands: bands)
    }

    private func band(_ mhz: Double, rat: Rat? = .lte, tilt: Double? = nil) -> Band {
        Band(label: nil, rat: rat, frequencyMhz: mhz, eirpWatts: nil, tiltRange: nil, measuredTilt: tilt)
    }

    @Test func antennasGroupByDirectionWithOmniAndUndirectedLastAndTheHighestFirst() {
        let table = AntennaTable(
            antennas: [
                antenna(row: 1, azimuth: 240, height: 20),
                antenna(row: 2, azimuth: nil, height: 15),
                antenna(row: 3, azimuth: 120, height: 20, bands: [band(1800), band(800)]),
                antenna(row: 4, azimuth: 360, height: 10),
                antenna(row: 5, azimuth: 120.4, height: 25, bands: [band(2100)]),
            ],
            older: nil
        )

        #expect(table.groups.map(\.direction) == [.degrees(120), .degrees(240), .omni, nil])
        #expect(table.groups.first?.antennas.map(\.heightMeters) == [25, 20])
        #expect(table.groups.first?.frequencies == [800, 1800, 2100])
        #expect(table.directionCount == 2)
        #expect(table.heights.map(\.meters) == [25, 20, 15, 10])
        #expect(table.heights.map(\.count) == [1, 2, 1, 1])
        #expect(table.comparison == nil)
        #expect(table.groups.flatMap(\.antennas).filter(\.isNew).isEmpty)
    }

    @Test func comparingMarksNewChangedAndRemovedAntennas() throws {
        let current = [
            antenna(row: 1, azimuth: 120, eirp: 120, bands: [band(800, tilt: 5)]),
            antenna(row: 2, azimuth: 240, eirp: 100, bands: [band(1800, tilt: 2)]),
            antenna(row: 3, azimuth: 300, bands: [band(2100)]),
        ]
        let older = [
            antenna(row: 1, azimuth: 120, eirp: 100, bands: [band(800, tilt: 4)]),
            antenna(row: 2, azimuth: 240, eirp: 100, bands: [band(1800, tilt: 2)]),
            antenna(row: 9, azimuth: 60, height: 25, bands: [band(900)], model: "742215", manufacturer: "Kathrein"),
        ]

        let table = AntennaTable(antennas: current, older: older)
        let rows = table.groups.flatMap(\.antennas)

        let changed = try #require(rows.first { $0.lines.first?.clusters.first?.frequencies == [800] })
        #expect(changed.previousEirpWatts == 100)
        #expect(changed.lines.map(\.previousTilts) == [[4]])
        #expect(rows.filter(\.isNew).map { $0.lines.first?.clusters.first?.frequencies } == [[2100]])
        let summary = try #require(table.comparison)
        #expect(summary.added == 1)
        #expect(summary.changed == 1)
        #expect(summary.removed.map(\.model) == ["742215"])
        #expect(summary.removed.map(\.direction) == [.degrees(60)])
    }
}
