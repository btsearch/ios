import Foundation
import Testing
@testable import towerbird

@Suite @MainActor
struct CellChecksTests {
    private static let lte: EditJSON = ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 1, "pci": 10, "earfcn": 6200]
    private static let nr: EditJSON = ["bandId": 3, "sectorId": 11, "mode": "sa", "tac": 1, "gnbid": 1, "gnbidLength": 24, "clid": 1, "pci": 7]

    private let catalog = EditFixtures.catalog(bands: EditFixtures.bands + [
        EditFixtures.band(5, "umts", code: "I", number: 1, name: "UMTS 2100", mhz: 2100, duplex: "fdd"),
    ])

    private func rules(plan: Set<Int>? = [1, 2, 3, 4, 5]) -> CellRules {
        let networks = catalog.networkOptions(countryCode: "PL", besides: EditFixtures.orangePlmn)
        return CellRules(
            planBandIDs: plan,
            networks: networks,
            knownNetworkCodes: Set(networks.map(\.code)),
            allowsNetworks: true,
            band: { [catalog] in catalog.band($0) }
        )
    }

    private func lte(_ id: Int = 1, _ changes: EditJSON = [:]) -> EditJSON {
        EditFixtures.cell(id, .lte, Self.lte.merging(changes) { _, new in new })
    }

    private func nr(_ id: Int = 5, _ changes: EditJSON = [:]) -> EditJSON {
        EditFixtures.cell(id, .nr, Self.nr.merging(changes) { _, new in new })
    }

    private func draft(_ cells: EditJSON...) -> StationDraft {
        EditFixtures.draft(EditFixtures.station(cells: cells, sectors: [(11, 0), (12, 120)]), catalog: catalog)
    }

    private func issue(_ draft: StationDraft, rules: CellRules? = nil) -> String? {
        draft.validationIssue(rules: rules ?? self.rules())?.message
    }

    private func change(_ draft: StationDraft, cell id: Int, _ edit: (inout CellDraft) -> Void) {
        guard var cell = draft.cells.first(where: { $0.cellID == id }) else {
            Issue.record("no cell \(id)")
            return
        }
        edit(&cell)
        draft.saveCell(cell)
    }

    private func change(_ draft: StationDraft, cell id: Int, _ values: [CellField: String]) {
        change(draft, cell: id) { $0.values.merge(values) { _, new in new } }
    }

    private func note(_ draft: StationDraft) {
        change(draft, cell: draft.cells[0].cellID ?? 0) { $0.notes = "New mast" }
    }

    private func cell(_ draft: StationDraft, _ id: Int) -> CellDraft? {
        draft.cells.first { $0.cellID == id }
    }

    @Test func anUntouchedCellIsNeverCheckedAndAChangedOneIsCheckedWhole() throws {
        let broken = lte(1, ["pci": 999, "plmns": ["26003", "23430"]])
        let stored = draft(broken)
        stored.removeSector(try #require(stored.sectors.first { $0.sectorID == 11 }))
        #expect(issue(stored) == nil)
        note(stored)
        #expect(issue(stored) == "PCI: value from 0 to 503.")

        let offBand = draft(lte(1, ["earfcn": 1300]))
        note(offBand)
        #expect(issue(offBand) == "EARFCN: the channel doesn't fit the band.")

        let shared = draft(lte(1, ["plmns": ["26003", "23430"]]))
        change(shared, cell: 1) { $0.extraPlmns.append("26002") }
        #expect(issue(shared) == "Network 23430 isn't in the station's country.")

        let rebanded = draft(lte())
        change(rebanded, cell: 1) { cell in
            cell.values[.earfcn] = "1300"
            cell.bandID = 2
        }
        #expect(issue(rebanded, rules: rules(plan: [1])) == "Band: not in this country's band plan.")
        #expect(issue(rebanded, rules: rules(plan: nil)) == nil, "a plan still loading")
    }

    @Test func aRequiredNumberTheCellHadCantBeCleared() {
        let cleared = draft(lte())
        change(cleared, cell: 1, [.clid: ""])
        #expect(issue(cleared) == "Enter the LTE CLID.")

        let unknownTogether = draft(lte())
        change(unknownTogether, cell: 1, [.enbid: "", .clid: ""])
        #expect(issue(unknownTogether) == nil)

        var noClid = lte()
        noClid["clid"] = nil
        let neverHad = draft(noClid)
        change(neverHad, cell: 1, [.pci: "11"])
        #expect(issue(neverHad) == nil)

        let tacPerCell = draft(lte(), lte(2, ["clid": 2, "pci": 11, "tac": 1]))
        change(tacPerCell, cell: 1, [.tac: ""])
        #expect(issue(tacPerCell) == "Enter the LTE TAC.")
    }

    @Test func aCellCantRepeatAnothersIdentity() throws {
        let repeated = draft(lte(), lte(2, ["clid": 2, "pci": 11]))
        change(repeated, cell: 2, [.clid: "1"])
        #expect(issue(repeated) == "eNBID + CLID appears more than once on this station.")

        repeated.removeCell(try #require(cell(repeated, 1)))
        #expect(issue(repeated) == nil, "a removed cell repeats nothing")

        let unknownNode = draft(lte(1, ["enbid": 0, "clid": 0]), lte(2, ["enbid": 0, "clid": 0]))
        change(unknownNode, cell: 2, [.pci: "12"])
        #expect(issue(unknownNode) == nil)
    }

    @Test func aPciRepeatsOnOneBandNodeAndChannel() throws {
        let sameChannel = draft(lte(), lte(2, ["clid": 2, "pci": 11]))
        change(sameChannel, cell: 2, [.pci: "10"])
        #expect(issue(sameChannel) == "PCI 10 appears more than once on this band.")

        let otherChannel = draft(lte(), lte(2, ["clid": 2, "pci": 11]))
        change(otherChannel, cell: 2, [.pci: "10", .earfcn: "6300"])
        #expect(issue(otherChannel) == nil)

        let nsa: EditJSON = ["mode": "nsa", "pci": 8]
        let oneSector = draft(nr(), nr(6, nsa))
        change(oneSector, cell: 6, [.pci: "7"])
        #expect(issue(oneSector) == nil, "SA and NSA on one sector")

        let twoSectors = draft(nr(), nr(6, nsa.merging(["sectorId": 12]) { _, new in new }))
        change(twoSectors, cell: 6, [.pci: "7"])
        #expect(issue(twoSectors) == "PCI 7 appears more than once on this band.")

        let apart = draft(nr(), nr(6, ["mode": "nsa", "pci": 7]))
        #expect(issue(apart) == nil)
        change(apart, cell: 6) { $0.sectorRef = .existing(id: 12) }
        #expect(issue(apart) == "PCI 7 appears more than once on this band.", "the pair no longer shares a sector")
    }

    @Test(arguments: [
        (["26002", "26006"], nil),
        (["26002", "23430"], "Network 23430 isn't in the station's country."),
        (["1", "2", "3", "4", "5", "6"], "LTE: at most 5 networks besides the owner's."),
    ] as [([String], String?)])
    func aCellTakesALimitedNumberOfItsCountrysNetworks(codes: [String], expected: String?) {
        let draft = draft(lte())
        change(draft, cell: 1) { $0.extraPlmns = codes }
        #expect(issue(draft) == expected)
    }

    @Test func aNewCellCopyingItsSiblingsNetworksIsRefusedWhereTheCountryTakesNone() {
        var poland = EditFixtures.poland
        poland["capabilities"] = ["official": true, "cellNetworks": false]
        let catalog = EditFixtures.catalog(countries: [poland])
        let draft = EditFixtures.draft(EditFixtures.station(cells: [lte(1, ["plmns": ["26003", "26002"]])], sectors: [(11, 0)]), catalog: catalog)
        var cell = draft.editingCopy(of: draft.newCell(rat: .lte))
        cell.values[.clid] = "2"
        cell.values[.pci] = "11"
        draft.saveCell(cell)

        #expect(cell.extraPlmns == ["26002"])
        #expect(draft.validationIssue(rules: catalog.cellRules(for: draft))?.message == "LTE: this country takes no networks besides the owner's.")
    }

    @Test func deletedCellsCountTowardsTheChangeLimit() throws {
        let cells = (1...StationDraft.maxCellChanges + 1).map { EditFixtures.cell($0, .gsm, ["lac": 1, "cid": $0]) }
        let draft = EditFixtures.draft(EditFixtures.station(cells: cells), catalog: catalog)
        for cell in draft.cells.dropFirst() { draft.removeCell(cell) }
        #expect(issue(draft) == nil)

        draft.removeCell(try #require(draft.cells.first))
        #expect(issue(draft) == "At most 200 cell changes per submission.")
    }

    @Test func aRestoredCellComesBackInPlaceWithItsEdits() throws {
        let draft = draft(lte(), lte(2, ["clid": 2, "pci": 11]))
        change(draft, cell: 1, [.pci: "12"])
        let edited = draft.snapshot
        let first = try #require(cell(draft, 1))

        draft.removeCell(first)

        #expect(EditFixtures.encoded(draft.changes().cells ?? []) == EditFixtures.normalized(#"[{"action":"delete","id":1}]"#))
        draft.restoreCell(try #require(draft.removedCells.first))
        #expect(draft.snapshot == edited)
        #expect(draft.cells.map(\.cellID) == [1, 2])
    }

    @Test func aCellRestoredAfterItsSectorWentHasNoSector() throws {
        let draft = draft(nr())
        draft.removeCell(try #require(cell(draft, 5)))
        draft.removeSector(try #require(draft.sectors.first { $0.sectorID == 11 }))

        draft.restoreCell(try #require(draft.removedCells.first))

        #expect(draft.cells.count == 1)
        #expect(draft.cells.first?.sectorRef == nil)
    }

    @Test func aCopyKeepsTheNetworksAndNoteButNotWhatIdentifiesTheCell() throws {
        let draft = draft(lte(1, ["sectorId": 11, "notes": "Mast", "plmns": ["26003", "26002"]]), lte(2, ["clid": 2, "pci": 11]))
        let source = try #require(cell(draft, 1))

        var copy = draft.duplicateCell(source)
        copy.values[.clid] = "3"
        draft.saveCell(copy)

        #expect(draft.cells.map(\.cellID) == [1, nil, 2], "under its source")
        let expected = #"""
        [{"action":"create","rat":"lte","bandId":1,"cellType":"macro","tac":53303,"enbid":100,"clid":3,"earfcn":6200,
          "supportsIot":false,"notes":"Mast","plmns":["26003","26002"]}]
        """#
        #expect(EditFixtures.encoded(draft.changes().cells ?? []) == EditFixtures.normalized(expected))
        #expect(draft.newCell(rat: .lte).extraPlmns == ["26002"], "a new cell starts with the first one's networks")
    }

    @Test func aCancelledCopyLeavesTheCellsAlone() throws {
        let draft = draft(lte(1), lte(2, ["clid": 2, "pci": 11]))

        _ = draft.duplicateCell(try #require(cell(draft, 1)))

        #expect(draft.cells.map(\.cellID) == [1, 2])
        #expect(draft.changes().cells == nil)
    }

    @Test func clearedNotesAndNetworksAreSent() throws {
        let draft = draft(lte(1, ["notes": "Mast", "plmns": ["26003", "26002"]]))
        #expect(draft.changes().cells == nil)

        change(draft, cell: 1) { cell in
            cell.notes = " "
            cell.extraPlmns = []
        }

        let expected = #"[{"action":"update","id":1,"notes":null,"plmns":["26003"]}]"#
        #expect(EditFixtures.encoded(draft.changes().cells ?? []) == EditFixtures.normalized(expected))
    }

    @Test func nrIdentitiesMustFitThirtySixBits() {
        let unsectored = nr(3, ["sectorId": NSNull(), "tac": 53303, "gnbid": 123_456])
        #expect(issue(draft(unsectored)) == nil)

        let wideGnbid = draft(unsectored)
        change(wideGnbid, cell: 3, [.gnbid: String(1 << 24)])
        let wideClid = draft(unsectored)
        change(wideClid, cell: 3, [.clid: "4096"])

        #expect(issue(wideGnbid) == "gNBID 16777216 doesn't fit in 24 bits.")
        #expect(issue(wideClid) == "CLID 4096 is too large for a 24-bit gNBID.")
    }
}
