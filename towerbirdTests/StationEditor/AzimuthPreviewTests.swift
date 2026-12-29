import Testing
@testable import towerbird

@Suite @MainActor
struct AzimuthPreviewTests {
    private func draft(_ rows: [(key: String, degrees: Int?, cells: Int)]) -> StationDraft {
        let draft = StationDraft(newStationWith: EditConventions(country: nil, operator: nil), operatorID: nil)
        for row in rows {
            draft.addSector(degrees: row.degrees, key: row.key)
            draft.addCells((0..<row.cells).map { _ in CellDraft(rat: .gsm, mode: nil, sectorRef: .new(key: row.key)) })
        }
        return draft
    }

    private func described(_ lines: [AzimuthPreviewLine]) -> [String] {
        lines.map { line in
            [line.id, "\(line.kind)", line.rowID ?? "-", line.current.map(String.init) ?? "-", String(line.next), String(line.cellCount)].joined(separator: " ")
        }
    }

    @Test func fetchedAzimuthsPairEqualThenNearRowsAndAddTheRest() {
        let draft = draft([("r1", 0, 3), ("r2", 120, 2), ("r3", 240, 0)])

        #expect(described(draft.azimuthPreviewLines(for: [0, 130, 250, 300])) == [
            "row:r1 unchanged r1 0 0 3",
            "row:r2 changed r2 120 130 2",
            "row:r3 changed r3 240 250 0",
            "new:300 added - - 300 0",
        ])
    }

    @Test func aBlankRowStillTakesAValueWhenTheStationIsAtTheLimit() {
        let fillers = (0..<(StationDraft.maxSectors - 3)).map { (key: "f\($0)", degrees: Int?(190 + $0 * 10), cells: 0) }
        let draft = draft([("a", 0, 0), ("b", 180, 0), ("blank", nil, 0)] + fillers)

        let lines = draft.azimuthPreviewLines(for: [0, 90])

        #expect(described(lines) == ["row:a unchanged a 0 0 0", "new:90 added blank - 90 0"])
        draft.applyAzimuthPreview(lines, ticked: ["new:90"])
        #expect(draft.sectors.count == StationDraft.maxSectors)
        #expect(draft.sectors.first { $0.id == "blank" }?.azimuth == "90")
    }

    @Test func nearAzimuthsPairAcrossNorth() {
        #expect(described(draft([("r", 350, 1)]).azimuthPreviewLines(for: [10])) == ["row:r changed r 350 10 1"])
    }

    @Test(arguments: [(60, "row:r changed r 0 60 0"), (61, "new:61 added - - 61 0")])
    func sixtyDegreesApartStillPairsButSixtyOneDoesNot(fetched: Int, line: String) {
        #expect(described(draft([("r", 0, 0)]).azimuthPreviewLines(for: [fetched])) == [line])
    }

    @Test func anImportedOmniPairsWithAnOmniRowAndNotWithNorth() {
        let draft = draft([("n", 0, 2), ("o", Sector.omnidirectional, 1)])

        let lines = draft.azimuthPreviewLines(for: AzimuthImport.sectorDegrees([360, 10]))

        #expect(described(lines) == ["row:n changed n 0 10 2", "row:o unchanged o 360 360 1"])
    }

    @Test func aTickedAddedAzimuthFillsTheBlankRow() {
        let draft = draft([("sector-11", 0, 0), ("s1", nil, 0)])
        let lines = draft.azimuthPreviewLines(for: [0, 120, 240])
        #expect(lines.map(\.id) == ["row:sector-11", "new:120", "new:240"])

        draft.applyAzimuthPreview(lines, ticked: ["new:120"])

        #expect(draft.sectors.map(\.azimuth) == ["0", "120"])
    }

    @Test func aTickedAddedAzimuthFillsTheBlankRowEvenWhenAnEarlierOneIsUnticked() {
        let draft = draft([("sector-11", 0, 0), ("s1", nil, 0)])
        let lines = draft.azimuthPreviewLines(for: [0, 120, 240])

        draft.applyAzimuthPreview(lines, ticked: ["new:240"])

        #expect(draft.sectors.map(\.azimuth) == ["0", "240"])
    }
}
