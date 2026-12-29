import Foundation
import Testing
@testable import towerbird

@MainActor
struct ShownCoverageTests {
    private static func bands(_ cells: [String]) throws -> [CoverageBand] {
        let record: Station = try StationTestFixtures.decode(StationTestFixtures.station(
            id: 7,
            cells: (0..<6).map { StationTestFixtures.cell(100 + $0, "lte", band: 1, ["sectorId": 200 + $0 % 3]) },
            sectors: [40, 160, 280].enumerated().map { StationTestFixtures.sector(200 + $0, $1) }
        ))
        let location: Location = try StationTestFixtures.decode(StationTestFixtures.location)
        let catalog = try StationTestFixtures.catalog()
        let measured = try decoded([MeasuredCell].self, "[" + cells.joined(separator: ",") + "]")
        return CoverageBand.bands(of: measured, station: CoverageStation(record, at: location, catalog: catalog), catalog: catalog)
    }

    private static func ready(_ bands: [CoverageBand], band: BandLabel.Key? = nil, cellID: Int? = nil, metric: CoverageMetric = .level) throws -> ShownCoverage.Ready {
        let choice = CoverageChoice(place: .station(id: 7, locationID: 501), band: band, cellID: cellID, metric: metric)
        return try #require(ShownCoverage(content: .init(bands, choice: choice)).ready)
    }

    @Test
    func theBandWithTheMostReadingsOpensUnlessABandOrACellWasPicked() throws {
        let bands = try Self.bands([
            MeasuredFixtures.cell(10, band: 1, cellID: 100, samples: 5),
            MeasuredFixtures.cell(11, band: 2, cellID: 101, samples: 9),
        ])

        #expect(try Self.ready(bands).band.label.label == "1800")
        #expect(try Self.ready(bands, band: bands.first { $0.label.label == "800" }?.id).band.label.label == "800")
        #expect(try Self.ready(bands, cellID: 10).band.label.label == "800")
        #expect(try Self.ready(bands, cellID: 999).cell == nil)
        #expect(ShownCoverage(content: .init([], choice: CoverageChoice(place: .station(id: 7, locationID: 501)))).note == .empty)
    }

    @Test
    func anotherBandKeepsTheDirectionOnlyWhereItHasACellThere() throws {
        let bands = try Self.bands([
            MeasuredFixtures.cell(10, band: 1, cellID: 100),
            MeasuredFixtures.cell(11, band: 1, cellID: 101),
            MeasuredFixtures.cell(12, band: 2, cellID: 104),
        ])
        let low = try #require(bands.first { $0.label.label == "800" })
        let high = try #require(bands.first { $0.label.label == "1800" })

        #expect(low.cells.map(\.id) == [10, 11])
        #expect(high.cell(facing: low.cells[1])?.id == 12)
        #expect(high.cell(facing: low.cells[0]) == nil)
    }

    @Test
    func theStripNamesFourDirectionsAtMostAndCountsEveryCellBeyondThat() throws {
        let twoOneWay = try Self.ready(Self.bands([
            MeasuredFixtures.cell(10, cellID: 100), MeasuredFixtures.cell(11, cellID: 101), MeasuredFixtures.cell(12, cellID: 104),
        ]))
        guard case let .directions(cells) = twoOneWay.legend else {
            Issue.record("Expected directions")
            return
        }
        #expect(cells.map(\.id) == [10, 11])

        let unmatched = try Self.ready(Self.bands((20..<25).map { MeasuredFixtures.cell($0, fields: #""clid":\#($0)"#) }))
        #expect(unmatched.legend == .count(5))
        #expect(unmatched.band.cells.map(\.isMissingFromDatabase) == Array(repeating: true, count: 5))
    }

    @Test
    func cellsOfAnEstimatedStationAreNamedByTheirDirectionAmongAllBands() throws {
        let site = EstimatedSite.fixture(id: 9, operatorID: 6, latitude: 50.24, longitude: 19.02)
        let measured = try decoded([MeasuredCell].self, "[" + [
            MeasuredFixtures.cell(10, band: 1, geometry: MeasuredFixtures.geometry(bearing: 42)),
            MeasuredFixtures.cell(11, band: 1, fields: #""clid":7"#),
            MeasuredFixtures.cell(12, band: 2, geometry: MeasuredFixtures.geometry(bearing: 5)),
        ].joined(separator: ",") + "]")
        let catalog = try StationTestFixtures.catalog()
        let station = CoverageStation(EstimatedStation(operatorID: 6, sites: [site]), catalog: catalog)
        let bands = CoverageBand.bands(of: measured, station: station, catalog: catalog)
        let cells = try #require(bands.first { $0.label.label == "800" }).cells

        #expect(cells.map(\.mapLabel) == ["A2", "7"])
        #expect(cells.map(\.shortName) == ["A2", "7"])
        #expect(cells.map(\.name) == ["A2 42°", "CLID 7"])
    }

    @Test
    func aTechnologyWithoutSinrFallsBackToTheLevel() throws {
        let lte = try Self.bands([MeasuredFixtures.cell(10, cellID: 100)])
        let gsm = try Self.bands([MeasuredFixtures.cell(10, rat: "gsm", band: 99, fields: #""cid":4"#)])

        #expect(try Self.ready(lte, cellID: 10, metric: .sinr).metric == .sinr)
        #expect(try Self.ready(gsm, cellID: 10, metric: .sinr).metric == .level)
    }
}
