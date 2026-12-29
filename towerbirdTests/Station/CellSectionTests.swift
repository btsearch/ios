import Foundation
import Testing
@testable import towerbird

@MainActor
struct CellSectionTests {
    private func cells(_ json: String...) throws -> [Cell] {
        try decoded([Cell].self, "[" + json.joined(separator: ",") + "]")
    }

    private func sectors(_ azimuths: [(Int, Int?)]) -> [Sector] {
        azimuths.map { Sector(id: $0.0, azimuth: $0.1) }
    }

    @Test func lteCellsSplitByEnbidAndBandWithLowerBandsFirst() throws {
        let catalog = try StationTestFixtures.catalog()
        let cells = try cells(
            #"{"id":1,"rat":"lte","bandId":2,"enbid":100,"clid":3,"tac":5,"earfcn":1300}"#,
            #"{"id":2,"rat":"lte","bandId":1,"enbid":100,"clid":2,"tac":5,"earfcn":6200}"#,
            #"{"id":3,"rat":"lte","bandId":1,"enbid":200,"clid":1,"tac":5,"earfcn":6200}"#,
            #"{"id":4,"rat":"lte","bandId":1,"enbid":100,"clid":1,"tac":5,"earfcn":6200}"#
        )

        let section = try #require(CellSection.make(cells: cells, sectors: [], catalog: catalog).only)

        #expect(section.groups.map { "\($0.band?.labelMhz ?? 0)/\($0.node ?? 0)" } == ["800/100", "800/200", "1800/100"])
        #expect(section.groups.first?.cells.map(\.id) == [4, 2])
        #expect(section.hasSeveralNodes)
        #expect(section.sharedLine == "TAC 5\u{2003}2 eNBIDs")
    }

    @Test func nsaCellsAreNotSplitByGnbidAndComeAfterSa() throws {
        let catalog = try StationTestFixtures.catalog()
        let cells = try cells(
            #"{"id":1,"rat":"nr","bandId":3,"mode":"nsa","gnbid":5,"pci":10,"arfcn":630000}"#,
            #"{"id":2,"rat":"nr","bandId":3,"mode":"nsa","gnbid":6,"pci":11,"arfcn":630000}"#,
            #"{"id":3,"rat":"nr","bandId":3,"mode":"sa","gnbid":4294967295,"tac":9,"clid":1,"arfcn":630000}"#
        )

        let section = try #require(CellSection.make(cells: cells, sectors: [], catalog: catalog).only)

        #expect(section.groups.map(\.mode) == [.sa, .nsa])
        #expect(section.groups.map(\.node) == [4_294_967_295, nil])
        #expect(section.sharedLine == "gNBID 4294967295\u{2003}TAC 9")
    }

    @Test func azimuthsComeFromLinkedSectorsWithNullAsOmni() throws {
        let catalog = try StationTestFixtures.catalog()
        let cells = try cells(
            #"{"id":1,"rat":"lte","bandId":1,"enbid":1,"clid":1,"sectorId":10}"#,
            #"{"id":2,"rat":"lte","bandId":1,"enbid":1,"clid":2,"sectorId":11}"#,
            #"{"id":3,"rat":"lte","bandId":1,"enbid":1,"clid":3,"sectorId":99}"#
        )

        let group = try #require(CellSection.make(cells: cells, sectors: sectors([(10, 120), (11, nil)]), catalog: catalog).only?.groups.only)

        #expect(group.azimuths == [1: "120°", 2: Azimuth.omni.shortTitle])
    }

    @Test func sectionsGoNrThenLteThenGsm() throws {
        let catalog = try StationTestFixtures.catalog()
        let cells = try cells(
            #"{"id":1,"rat":"lte","bandId":1,"enbid":100,"clid":1,"earfcn":6200}"#,
            #"{"id":4,"rat":"nr","bandId":3,"mode":"sa","gnbid":9,"clid":1}"#,
            #"{"id":5,"rat":"gsm","bandId":4,"lac":1,"cid":7}"#
        )

        #expect(CellSection.make(cells: cells, sectors: [], catalog: catalog).map(\.rat) == [.nr, .lte, .gsm])
    }

    @Test func nsaCellsFollowTheAzimuthThenThePciWithOmniTiedWithUnlinked() throws {
        let groups = try mixedNrGroups()

        #expect(groups.first { $0.mode == .nsa }?.cells.map(\.id) == [4, 3, 1, 2, 7])
    }

    @Test func saCellsKeepTheirCellOrder() throws {
        let groups = try mixedNrGroups()

        #expect(groups.first { $0.mode == .sa }?.cells.map(\.id) == [6, 5])
    }

    @Test func nrCellsWithoutAModeAreSa() throws {
        let groups = try mixedNrGroups()

        #expect(groups.first { $0.mode == nil }?.cells.map(\.id) == [9, 8])
    }

    private func mixedNrGroups() throws -> [CellGroup] {
        let catalog = try StationTestFixtures.catalog()
        func nr(_ id: Int, _ mode: String?, pci: Int, sector: Int?, clid: Int? = nil) -> String {
            let fields = ["\"id\":\(id)", "\"rat\":\"nr\"", "\"bandId\":3", "\"pci\":\(pci)", "\"arfcn\":630000"]
                + [mode.map { "\"mode\":\"\($0)\"" }, clid.map { "\"clid\":\($0)" }, sector.map { "\"sectorId\":\($0)" }].compactMap { $0 }
            return "{" + fields.joined(separator: ",") + "}"
        }
        func sa(_ id: Int, clid: Int, sector: Int) -> String {
            #"{"id":\#(id),"rat":"nr","bandId":3,"mode":"sa","gnbid":5,"clid":\#(clid),"pci":1,"arfcn":630000,"sectorId":\#(sector)}"#
        }
        let cells = try cells(
            nr(1, "nsa", pci: 12, sector: 10),
            nr(2, "nsa", pci: 9, sector: nil),
            nr(3, "nsa", pci: 11, sector: 11),
            nr(4, "nsa", pci: 10, sector: 11),
            nr(7, "nsa", pci: 13, sector: 12),
            nr(8, nil, pci: 20, sector: 11, clid: 2),
            nr(9, nil, pci: 21, sector: 10, clid: 1),
            sa(5, clid: 2, sector: 11),
            sa(6, clid: 1, sector: 10)
        )
        return try #require(CellSection.make(cells: cells, sectors: sectors([(10, 240), (11, 120), (12, nil)]), catalog: catalog).only).groups
    }
}

private extension Array {
    var only: Element? { count == 1 ? first : nil }
}
