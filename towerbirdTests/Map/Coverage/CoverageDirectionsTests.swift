import Foundation
import Testing
@testable import towerbird

struct CoverageDirectionsTests {
    private static func colors(azimuths: [Int?], unmatched: Int = 0) throws -> [Int?] {
        let cells = azimuths.indices.map { MeasuredFixtures.cell($0, cellID: 100 + $0) }
            + (0..<unmatched).map { MeasuredFixtures.cell(azimuths.count + $0, geometry: MeasuredFixtures.geometry(bearing: 40)) }
        return try colors(of: cells, azimuths: azimuths)
    }

    private static func colors(of cells: [String], azimuths: [Int?]) throws -> [Int?] {
        let station: Station = try StationTestFixtures.decode(StationTestFixtures.station(
            cells: azimuths.indices.map { StationTestFixtures.cell(100 + $0, "lte", band: 1, ["sectorId": 200 + $0]) },
            sectors: azimuths.enumerated().map { StationTestFixtures.sector(200 + $0, $1) }
        ))
        let measured = try decoded([MeasuredCell].self, "[" + cells.joined(separator: ",") + "]")
        let indexes = CoverageDirections.colorIndexes(of: measured, station: station)
        return measured.map { indexes[$0.id] }
    }

    @Test
    func aDirectionKeepsItsColorWhicheverCellsWereMeasured() throws {
        #expect(try Self.colors(azimuths: [40, 160, 280, 162, nil], unmatched: 1) == [0, 1, 2, 1, nil, nil])
        #expect(try Self.colors(of: [MeasuredFixtures.cell(1, cellID: 102)], azimuths: [40, 160, 280]) == [2])
    }

    @Test
    func sixDirectionsTakeSixColorsAndASeventhNeverMatchesItsNeighbour() throws {
        #expect(try Self.colors(azimuths: [0, 60, 120, 180, 240, 300]) == [0, 1, 2, 3, 4, 5])
        #expect(try Self.colors(azimuths: [0, 50, 100, 150, 200, 250, 300]) == [0, 1, 2, 3, 4, 0, 1])
        #expect(try Self.colors(azimuths: [0, 45, 90, 135, 180, 225, 270, 315]) == [0, 1, 2, 3, 4, 5, 0, 1])
    }

    @Test
    func nearAzimuthsAreOneDirectionAcrossNorthTooAndNeverChain() throws {
        #expect(try Self.colors(azimuths: [359, 1, 120, 121, 240]) == [0, 0, 1, 1, 2])
        #expect(try Self.colors(azimuths: [240, 121, 120, 1, 359]) == [2, 1, 1, 0, 0])
        #expect(try Self.colors(azimuths: [100, 115, 130, 145]) == [0, 1, 2, 2])
    }

    @Test
    func measuredBearingsGiveTheDirectionsOnlyWithoutAnyAzimuth() throws {
        let cells = [170.5, 52.2, 60].enumerated().map { MeasuredFixtures.cell($0, geometry: MeasuredFixtures.geometry(bearing: $1)) } + [MeasuredFixtures.cell(3)]

        #expect(try Self.colors(of: cells, azimuths: []) == [1, 0, 0, nil])
        #expect(try Self.colors(of: cells, azimuths: [nil]) == [1, 0, 0, nil])
        #expect(try Self.colors(of: cells, azimuths: [90]) == [nil, nil, nil, nil])
    }
}
