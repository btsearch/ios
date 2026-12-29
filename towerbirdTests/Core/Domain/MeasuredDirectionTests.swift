import Foundation
import Testing
@testable import towerbird

struct MeasuredDirectionTests {
    private static func cells(_ cells: [String]) throws -> [MeasuredCell] {
        try decoded([MeasuredCell].self, "[" + cells.joined(separator: ",") + "]")
    }

    private static func cell(_ id: Int, rat: String = "lte", band: Int = 1, bearing: Double, spread: Double = 60) -> String {
        MeasuredFixtures.cell(id, rat: rat, band: band, geometry: MeasuredFixtures.geometry(bearing: bearing, spread: spread))
    }

    @Test
    func aDirectionAcrossNorthComesFirstWithItsMeanAndTheCellsKeepTheirOwnBearing() throws {
        let directions = try Self.cells([
            Self.cell(1, bearing: 180, spread: 40), Self.cell(2, bearing: 350, spread: 50), Self.cell(3, bearing: 10, spread: 70), MeasuredFixtures.cell(4),
        ]).measuredDirections()

        #expect(directions.map(\.label) == ["A1", "A2"])
        #expect(directions.map(\.degrees) == [0, 180])
        #expect(directions.map(\.spreadDegrees) == [60, 40])
        #expect(directions.cellDirections().mapValues(\.text) == [1: "A2 180°", 2: "A1 350°", 3: "A1 10°"])
    }

    @Test
    func theCellsOfEveryBandShareTheirDirections() throws {
        let directions = try Self.cells([
            Self.cell(1, band: 1, bearing: 240), Self.cell(2, rat: "nr", band: 78, bearing: 42), Self.cell(3, band: 20, bearing: 55.6), Self.cell(4, band: 3, bearing: 359.8),
        ]).measuredDirections()

        #expect(directions.map { $0.cells.map(\.id) } == [[2, 3], [1], [4]])
        #expect(directions.cellDirections().mapValues(\.text) == [1: "A2 240°", 2: "A1 42°", 3: "A1 56°", 4: "A3 0°"])
    }

    @Test
    func aDirectionNeverSpansMoreThanThirtyDegrees() throws {
        let directions = try Self.cells([0.0, 25, 35].enumerated().map { Self.cell($0, bearing: $1) }).measuredDirections()

        #expect(directions.map(\.degrees) == [0, 30])
    }
}
