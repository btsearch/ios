import CoreLocation
import Foundation
import Testing
@testable import towerbird

struct MeasuredCellTests {
    private typealias Fixtures = MeasuredFixtures

    private static let station = CLLocationCoordinate2D(latitude: 50, longitude: 20)

    @Test
    func eachTechnologyReadsItsOwnIdentity() throws {
        let page = try decoded(Page<MeasuredCell>.self, Fixtures.page([
            Fixtures.cell(1, rat: "gsm", fields: #""lac":58,"cid":4101,"bsic":12,"arfcn":70"#),
            Fixtures.cell(2, rat: "umts", fields: #""lac":59,"rnc":300,"cid":77,"longCid":19660877,"psc":401,"uarfcn":null"#),
            Fixtures.cell(3, rat: "lte", fields: #""enbid":60213,"clid":21,"eci":15414549,"tac":4021,"pci":214,"earfcn":1300"#),
            Fixtures.cell(4, rat: "nr", fields: #""gnbid":90000,"clid":5,"nci":1474560005,"tac":null,"pci":null"#),
        ]))

        #expect(page.data.map(\.number) == [4101, 77, 21, 5])
        #expect(page.data.map(\.physicalID) == [12, 401, 214, nil])
        #expect(page.data.map(\.areaCode) == [58, 59, 4021, nil])
        #expect(page.data.map(\.waitsForSecondPerson) == [false, false, false, true])

        let rows = page.data.map(\.tableCell)
        #expect(rows.map(\.channel) == [nil, nil, 1300, nil])
        #expect(page.data.map { $0.value(for: .arfcn) } == [70, nil, nil, nil])
        #expect(rows.map { $0.schema.nodeField.flatMap($0.value(for:)) } == [nil, 300, 60213, 90000])
        #expect(rows.map(\.schema.isNonStandalone) == [false, false, false, false])
        #expect(rows.map(\.sightings) == page.data.map(\.sightings))
    }

    @Test
    func shapesPutTheLongitudeFirstAndSurviveAnUnknownEdge() throws {
        let shape = #""clid":1,"footprint":{"type":"Polygon","coordinates":[[[19.1,50.2],[19.3,50.4],[19.1,50.2]]]},"#
            + #""edges":[{"kind":"faded","lengthMeters":420,"geometry":{"type":"MultiLineString","coordinates":[[[19.1,50.2],[19.3,50.4]]]}},"#
            + #"{"kind":"walled","lengthMeters":5,"geometry":{"type":"MultiLineString","coordinates":[]}}]"#
        let cell = try decoded(MeasuredCell.self, Fixtures.cell(1, geometry: Fixtures.geometry(bearing: 118), fields: shape))

        let ring = try #require(cell.footprint?.coordinates.first)
        #expect(ring.map(\.latitude) == [50.2, 50.4, 50.2])
        #expect(ring.map(\.longitude) == [19.1, 19.3, 19.1])
        #expect(cell.edges?.map(\.kind) == [.faded, .other])
    }

    @Test
    func ofSeveralMeasuredCellsOneDatabaseCellTakesTheBusiest() throws {
        let cells = try decoded([MeasuredCell].self, "[" + [
            Fixtures.cell(1, cellID: 10, samples: 5), Fixtures.cell(2, cellID: 10, samples: 9), Fixtures.cell(3, cellID: 10, samples: 7), Fixtures.cell(4),
        ].joined(separator: ",") + "]")
        #expect(cells.busiest(ofDatabaseCell: 10)?.id == 2)
    }

    private static func pointsAway(bearing: Double, spread: Double, azimuth: Azimuth?, metersOff: Double? = 0) throws -> Bool {
        let origin = metersOff.map { Geodesy.destination(from: station, distance: $0, bearing: 90) }
        let point = origin.map { #"{"latitude":\#($0.latitude),"longitude":\#($0.longitude)}"# } ?? "null"
        return try decoded(MeasuredCell.Geometry.self, Fixtures.geometry(bearing: bearing, spread: spread, origin: point)).pointsAway(from: azimuth, station: station)
    }

    @Test
    func aBearingDiffersOnceItsSpreadClearsTheSector() throws {
        #expect(try !Self.pointsAway(bearing: 190, spread: 60, azimuth: .degrees(100)))
        #expect(try Self.pointsAway(bearing: 191, spread: 60, azimuth: .degrees(100)))
        #expect(try !Self.pointsAway(bearing: 350, spread: 60, azimuth: .degrees(20)), "across north")
        #expect(try Self.pointsAway(bearing: 300, spread: 20, azimuth: .degrees(20)), "across north")
    }

    @Test
    func aWideSpreadAnOmniSectorAndAnotherOriginSayNothing() throws {
        #expect(try !Self.pointsAway(bearing: 280, spread: 120, azimuth: .degrees(100)))
        #expect(try !Self.pointsAway(bearing: 280, spread: 60, azimuth: .omni))
        #expect(try !Self.pointsAway(bearing: 280, spread: 60, azimuth: nil))
        #expect(try Self.pointsAway(bearing: 280, spread: 60, azimuth: .degrees(100), metersOff: 290))
        #expect(try !Self.pointsAway(bearing: 280, spread: 60, azimuth: .degrees(100), metersOff: 310))
        #expect(try Self.pointsAway(bearing: 280, spread: 60, azimuth: .degrees(100), metersOff: nil), "unknown origin")
    }

    @Test
    func onlyAMeasuredPhysicalIDThatDiffersIsPointedOut() throws {
        let measured = try decoded(MeasuredCell.self, Fixtures.cell(1, rat: "umts", fields: #""cid":1,"psc":401"#))
        let unconfirmed = try decoded(MeasuredCell.self, Fixtures.cell(1, rat: "umts", fields: #""cid":1,"psc":null"#))
        let same = try decoded(Cell.self, #"{"id":10,"rat":"umts","psc":401,"pci":9}"#)
        let other = try decoded(Cell.self, #"{"id":10,"rat":"umts","psc":214}"#)

        #expect(measured.physicalID(unlike: same) == nil)
        #expect(measured.physicalID(unlike: other) == 401)
        #expect(measured.physicalID(unlike: nil) == 401)
        #expect(unconfirmed.physicalID(unlike: other) == nil)
    }
}
