import Testing
@testable import towerbird

@Suite @MainActor
struct CellToolsTests {
    private let s1 = SectorRef.new(key: "s1")
    private let s2 = SectorRef.new(key: "s2")
    private let s3 = SectorRef.new(key: "s3")

    private func draft(_ cells: [(id: String, rat: Rat, bandID: Int?, pci: Int?, sector: SectorRef?)]) -> StationDraft {
        let draft = StationDraft(newStationWith: EditConventions(country: nil, operator: nil), operatorID: nil)
        draft.addCells(cells.map { cell in
            CellDraft(id: cell.id, rat: cell.rat, mode: nil, sectorRef: cell.sector, bandID: cell.bandID, values: cell.pci.map { [.pci: String($0)] } ?? [:])
        })
        return draft
    }

    private func lteDraft(_ cells: [EditJSON], conventions: EditJSON) -> StationDraft {
        var orange = EditFixtures.orange
        orange["conventions"] = conventions
        return EditFixtures.draft(EditFixtures.station(operator: orange, cells: cells), catalog: EditFixtures.catalog(operators: [EditFixtures.tMobile, orange]))
    }

    private func clidsAdded(to stored: [(band: Int, clid: Int)], sequencesStartAt digits: [Int]) throws -> [String] {
        let rule: EditJSON = ["clidStep": 1, "sequenceStart": ["eciDigit": "ones", "values": digits], "maxSectors": 6]
        let cells = stored.enumerated().map { index, cell in
            EditFixtures.cell(index + 1, .lte, ["bandId": cell.band, "tac": 53303, "enbid": 100, "clid": cell.clid])
        }
        let draft = lteDraft(cells, conventions: EditFixtures.operatorConventions(lteSectorRule: rule))
        try #require(draft.cellTools(for: .lte) { _ in nil }.first { $0.tool == .addRemainingCells }).apply()
        return draft.cells.filter { $0.cellID == nil }.compactMap { $0.values[.clid] }
    }

    private func syncByPci(_ draft: StationDraft, rat: Rat) -> CellToolOffer? {
        draft.cellTools(for: rat) { _ in nil }.first { $0.tool == .syncAzimuthsByPci }
    }

    private func sectors(_ draft: StationDraft) -> [String: SectorRef] {
        Dictionary(uniqueKeysWithValues: draft.cells.compactMap { cell in cell.sectorRef.map { (cell.id, $0) } })
    }

    @Test func lteCellsTakeTheAzimuthOfTheirPciOnTheBandThenAnyBand() throws {
        let draft = draft([
            ("a", .lte, 1, 10, s1),
            ("b", .lte, 1, 10, nil),
            ("c", .lte, 2, 10, nil),
            ("d", .lte, 3, 20, s2),
            ("e", .lte, 3, 20, s3),
            ("f", .lte, 3, 20, nil),
            ("g", .lte, 1, nil, nil),
        ])
        let tool = try #require(syncByPci(draft, rat: .lte))
        #expect(tool.isAvailable)

        tool.apply()

        #expect(sectors(draft) == ["a": s1, "b": s1, "c": s1, "d": s2, "e": s3])
        #expect(syncByPci(draft, rat: .lte)?.isAvailable == false)
    }

    @Test func nrCellsFallBackToTheLteCellWithTheirPci() throws {
        let draft = draft([
            ("lte", .lte, 1, 10, s1),
            ("nr", .nr, 3, 10, nil),
            ("nr2", .nr, 3, 11, s2),
            ("nr3", .nr, 4, 11, nil),
        ])

        try #require(syncByPci(draft, rat: .nr)).apply()

        #expect(sectors(draft) == ["lte": s1, "nr": s1, "nr2": s2, "nr3": s2])
        #expect(syncByPci(draft, rat: .gsm) == nil)
    }

    @Test func addRemainingCellsCompletesTheBandsSequence() throws {
        let rule: EditJSON = ["clidStep": 1, "sequenceStart": ["eciDigit": "ones", "values": [0, 3, 6, 9]], "maxSectors": 3]
        let draft = lteDraft([
            EditFixtures.cell(1, .lte, ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 1, "pci": 342, "earfcn": 6200]),
            EditFixtures.cell(2, .lte, ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 2, "pci": 343]),
        ], conventions: EditFixtures.operatorConventions(lteSectorRule: rule))
        let tool = try #require(draft.cellTools(for: .lte) { _ in nil }.first { $0.tool == .addRemainingCells })
        #expect(tool.isAvailable)

        tool.apply()

        let added = try #require(draft.cells.last)
        #expect(added.cellID == nil)
        #expect(added.values == [.tac: "53303", .enbid: "100", .clid: "0", .earfcn: "6200"])
        #expect(added.bandID == 1)
        #expect(added.sectorRef == nil)
        #expect(draft.cellTools(for: .lte) { _ in nil }.first { $0.tool == .addRemainingCells }?.isAvailable == false)
        #expect(draft.changes().cells?.map(\.action) == [.create])

        draft.saveCell(draft.newCell(rat: .lte))
        let ids = draft.cells.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func cellsThatFitTwoSequencesEquallyAddNothing() throws {
        #expect(try clidsAdded(to: [(1, 2), (1, 3)], sequencesStartAt: [0, 3, 6, 9]) == [])
        #expect(try clidsAdded(to: [(1, 1), (1, 2), (1, 3)], sequencesStartAt: [0, 3, 6, 9]) == ["0"], "a third cell settles it")
    }

    @Test func aBandWithMoreThanThreeSectorsSetsHowManyTheOthersGet() throws {
        #expect(try clidsAdded(to: [(1, 0), (1, 1), (1, 2), (2, 10), (2, 11)], sequencesStartAt: [0]) == ["12"])
        #expect(try clidsAdded(to: [(1, 0), (1, 1), (1, 2), (1, 3), (2, 10), (2, 11)], sequencesStartAt: [0]) == ["12", "13"])
    }

    @Test func aMissingOrZeroEarfcnTakesTheBandsDefault() throws {
        let draft = lteDraft([
            EditFixtures.cell(1, .lte, ["bandId": 1]),
            EditFixtures.cell(2, .lte, ["bandId": 1, "earfcn": 0]),
            EditFixtures.cell(3, .lte, ["bandId": 1, "earfcn": 6300]),
            EditFixtures.cell(4, .lte, ["bandId": 2]),
        ], conventions: EditFixtures.operatorConventions(defaultEarfcns: [["bandCode": "B20", "earfcn": 6200]]))
        func fillEarfcn() -> CellToolOffer? {
            draft.cellTools(for: .lte) { $0 == 1 ? "B20" : "B3" }.first { $0.tool == .fillEarfcn }
        }

        try #require(fillEarfcn()).apply()

        let earfcns = [1, 2, 3, 4].map { id in draft.cells.first { $0.cellID == id }?.number(.earfcn) }
        #expect(earfcns == [6200, 6200, 6300, nil])
        #expect(fillEarfcn()?.isAvailable == false)
    }
}
