import Foundation
import Testing
@testable import towerbird

@MainActor
struct MeasuredCellSectionTests {
    private static func cells(_ json: String...) throws -> [MeasuredCell] {
        try decoded([MeasuredCell].self, "[" + json.joined(separator: ",") + "]")
    }

    private static func groups(of cells: [MeasuredCell]) throws -> [CellGroup] {
        let directions = cells.measuredDirections().cellDirections()
        return try CellSection.make(measured: cells, directions: directions, catalog: StationTestFixtures.catalog()).flatMap(\.groups)
    }

    @Test
    func measuredCellsAreNamedByTheirDirectionInPlaceOfAnAzimuth() throws {
        let cells = try Self.cells(
            MeasuredFixtures.cell(1, geometry: MeasuredFixtures.geometry(bearing: 42), fields: #""clid":11,"pci":213"#),
            MeasuredFixtures.cell(2, geometry: MeasuredFixtures.geometry(bearing: 163), fields: #""clid":12,"pci":214"#),
            MeasuredFixtures.cell(3, fields: #""clid":13,"pci":215"#)
        )

        let group = try #require(try Self.groups(of: cells).first)
        let columns = CellColumn.columns(for: group)

        #expect(columns.map(\.title) == ["Direction", "CLID", "PCI"])
        #expect(group.cells.map { columns[0].value($0)?.name } == ["A1 42°", "A2 163°", nil])
        #expect(group.cells.map { columns[0].spoken($0) } == ["A1, 42 degrees", "A2, 163 degrees", nil])
        #expect(columns[1].spoken(group.cells[0]) == "CLID 11")
    }

    @Test
    func cellsWithoutDirectionsHaveNoDirectionColumn() throws {
        let group = try #require(try Self.groups(of: Self.cells(MeasuredFixtures.cell(1))).first)

        #expect(CellColumn.columns(for: group).map(\.title) == ["CLID"])
    }

    @Test
    func aBandTheAppDoesNotKnowIsAnnouncedAndA2GCellKeepsItsChannel() throws {
        let groups = try Self.groups(of: Self.cells(
            MeasuredFixtures.cell(1, band: 99, fields: #""clid":1,"reportedBands":[3,20]"#),
            MeasuredFixtures.cell(2, fields: #""clid":2,"reportedBands":[20]"#),
            MeasuredFixtures.cell(3, rat: "gsm", band: 4, fields: #""lac":1,"cid":7,"arfcn":62"#)
        ))

        #expect(groups.first { $0.band == nil }?.reportedBands == ["B3", "B20"])
        #expect(groups.first { $0.band?.id == 1 }?.reportedBands == [])
        #expect(groups.first { $0.rat == .gsm }?.channels == [62])
    }

    @Test
    func aRemarkOnAnEstimatedCellStaysUnderItsRow() throws {
        let measured = try Self.cells(MeasuredFixtures.cell(1, fields: #""clid":1,"isReservedForOperatorUse":true"#))
        let estimated = try #require(try Self.groups(of: measured).first)
        let database = try #require(CellSection.make(cells: measured.map(\.tableCell), sectors: [], catalog: StationTestFixtures.catalog()).first?.groups.first)

        #expect(estimated.hasNotes)
        #expect(!estimated.hasNotesColumn)
        #expect(database.hasNotesColumn)
    }

    @Test
    func anOpenedCellStaysWhenTheNewAnswerLacksIt() throws {
        let cells = try Self.cells(MeasuredFixtures.cell(1), MeasuredFixtures.cell(1, samples: 9), MeasuredFixtures.cell(2))
        let site = EstimatedSite.fixture(id: 5)
        let subject = MeasuredCellSubject.estimated(EstimatedStation(operatorID: 1, sites: [site]), cells[0], nil)

        #expect(subject.measured(in: nil) == cells[0])
        #expect(subject.measured(in: [cells[2]]) == cells[0])
        #expect(subject.measured(in: [cells[2], cells[1]])?.sampleCount == 9)
    }
}
