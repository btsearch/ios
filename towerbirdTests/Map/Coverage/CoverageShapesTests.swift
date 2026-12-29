import CoreLocation
import Testing
@testable import towerbird

struct CoverageShapesTests {
    private static func cells(_ cells: [String]) throws -> [CoverageCell] {
        try decoded([MeasuredCell].self, "[" + cells.joined(separator: ",") + "]").map { CoverageCell(measured: $0, azimuth: .degrees(40)) }
    }

    @Test
    func aTapInsideSeveralOutlinesPicksTheSmallest() throws {
        let cells = try Self.cells([
            MeasuredFixtures.cell(10, geometry: MeasuredFixtures.geometry(bearing: 40), footprint: MeasuredFixtures.square(side: 0.03)),
            MeasuredFixtures.cell(11, geometry: MeasuredFixtures.geometry(bearing: 160), footprint: MeasuredFixtures.square(side: 0.01)),
            MeasuredFixtures.cell(12),
        ])
        let built = MapFeatures.coverage(CoverageShapes(cells: cells, latitude: 50.24, longitude: 19.02, operatorColor: 0, wedgeMeters: 200), isDark: false)

        #expect(built.smallestCell(among: [10, 11]) == 11)
        #expect(built.smallestCell(among: [12]) == nil)
    }

    @Test
    func theMapFitsTheWholeWedgeOfACellWithTooFewMeasurements() throws {
        let station = CLLocationCoordinate2D(latitude: 50.24, longitude: 19.02)
        let cells = try Self.cells([
            MeasuredFixtures.cell(10),
            MeasuredFixtures.cell(11, geometry: MeasuredFixtures.geometry(bearing: 160), footprint: MeasuredFixtures.square(side: 0.01)),
        ])
        func reach(_ cell: CoverageCell, wedgeMeters: Double) -> Double {
            cell.outline(around: station, wedgeMeters: wedgeMeters).map { Geodesy.distance(station, $0) }.max() ?? 0
        }

        #expect(abs(reach(cells[0], wedgeMeters: 3000) - 3000) < 10)
        #expect(reach(cells[1], wedgeMeters: 200) == reach(cells[1], wedgeMeters: 3000))
    }
}
