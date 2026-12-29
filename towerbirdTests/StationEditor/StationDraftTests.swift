import CoreLocation
import Foundation
import Testing
@testable import towerbird

@Suite @MainActor
struct StationDraftTests {
    private let catalog = EditFixtures.catalog()
    private static let owner: EditJSON = ["id": 9, "countryCode": "PL", "name": "Example Towers"]

    private func station(extra: EditJSON = [:], structureNote: String? = nil) -> Station {
        var location = EditFixtures.location
        var structure: EditJSON = ["type": "latticeTower", "owner": Self.owner]
        if let structureNote { structure["note"] = structureNote }
        location["structure"] = structure
        let base: EditJSON = [
            "notes": "Roof",
            "identifiers": [["kind": "networksId", "value": "10001"], ["kind": "operatorName", "value": "SITE_CENTRE"]],
            "backhaul": ["medium": "fiber", "speedMbps": 10_000],
        ]
        return EditFixtures.station(
            cells: [
                EditFixtures.cell(1, .lte, ["bandId": 1, "sectorId": 11, "cellType": "macro", "tac": 12345, "enbid": 100_001, "clid": 11, "pci": 342, "earfcn": 6200]),
                EditFixtures.cell(2, .nr, ["bandId": 3, "sectorId": 12, "mode": "sa", "tac": 12345, "gnbid": 123_456, "gnbidLength": 24, "clid": 1, "pci": 559]),
            ],
            sectors: [(11, 0), (12, 120)],
            location: location,
            extra: base.merging(extra) { _, new in new }
        )
    }

    private func draft(_ station: Station? = nil) -> StationDraft {
        EditFixtures.draft(station ?? self.station(), catalog: catalog)
    }

    private func issue(_ draft: StationDraft) -> String? {
        draft.validationIssue(rules: catalog.cellRules(for: draft))?.message
    }

    private func json(_ value: (some Encodable)?) -> String? {
        value.map { EditFixtures.encoded($0) }
    }

    private func cell(_ draft: StationDraft, _ rat: Rat) throws -> CellDraft {
        try #require(draft.cells.first { $0.rat == rat })
    }

    @Test func aFailedRegionLookupOffersARetryUntilThePointMoves() {
        let draft = draft()
        let point = CLLocationCoordinate2D(latitude: 50.3, longitude: 19.1)
        draft.setPoint(point)
        draft.regionLookupDidFail(at: point)
        #expect(draft.regionLookupFailed)

        let attempt = draft.regionLookupAttempt
        draft.retryRegionLookup()
        #expect(!draft.regionLookupFailed)
        #expect(draft.regionLookupAttempt == attempt + 1)

        draft.regionLookupDidFail(at: point)
        draft.setPoint(CLLocationCoordinate2D(latitude: 50.4, longitude: 19.1))
        #expect(!draft.regionLookupFailed, "a new point gets its own lookup")
    }

    @Test func anUntouchedDraftSendsNothing() {
        let draft = draft()

        #expect(draft.changeCount(of: draft.changes()) == 0)
        #expect(EditFixtures.encoded(draft.payload()) == EditFixtures.normalized(#"{"action":"update","stationId":1862,"origin":"manual"}"#))
    }

    @Test func anOverlongOperatorNameIsNamedAfterTheOperatorLikeItsField() {
        let orange = EditFixtures.operatorJSON(EditFixtures.orangeID, name: "Orange", shortCode: "OPL", priority: 3, plmn: EditFixtures.orangePlmn, conventions: EditFixtures.operatorConventions(identifierKinds: EditFixtures.allIdentifierKinds))
        let draft = EditFixtures.draft(station(), catalog: EditFixtures.catalog(operators: [orange]))

        draft.setIdentifier(String(repeating: "A", count: StationDraft.identifierMaxLength + 1), for: .operatorName)

        #expect(draft.identifierMessage == "OPL name: at most \(StationDraft.identifierMaxLength) characters.")
    }

    @Test func storedTextWithStrayWhitespaceIsNoChange() {
        let padded = station(extra: ["siteId": "1001A ", "notes": "Roof\n", "backhaul": ["medium": "fiber", "speedMbps": 10_000, "model": "MW 80 "]], structureNote: " Mast")
        let draft = draft(padded)

        #expect(draft.changeCount(of: draft.changes()) == 0)
        #expect(EditFixtures.encoded(draft.payload()) == EditFixtures.normalized(#"{"action":"update","stationId":1862,"origin":"manual"}"#))
    }

    @Test func stationFieldsSetClearAndSendOnlyChangedIdentifiers() {
        let draft = draft()
        draft.setSiteID(" 1001A ")
        draft.setNotes("  ")
        draft.setIdentifier("SITE_NEW", for: .operatorName)
        draft.setIdentifier("", for: .networksId)

        let expected = #"""
        {"siteId":"1001A","notes":null,"identifiers":[{"kind":"networksId","value":null},{"kind":"operatorName","value":"SITE_NEW"}]}
        """#
        #expect(json(draft.changes().station) == EditFixtures.normalized(expected))
    }

    @Test func backhaulIsSentWholeOrClearedWithAModelOnlyForMicrowave() {
        let faster = draft()
        faster.setBackhaulSpeed("20000")
        faster.setBackhaulModel("ATN 910")
        #expect(json(faster.changes().station) == EditFixtures.normalized(#"{"backhaul":{"medium":"fiber","speedMbps":20000,"model":null}}"#))

        let radio = draft()
        radio.setBackhaulMedium(.microwave)
        radio.setBackhaulModel("ATN 910")
        #expect(json(radio.changes().station) == EditFixtures.normalized(#"{"backhaul":{"medium":"microwave","speedMbps":10000,"model":"ATN 910"}}"#))

        radio.setBackhaulMedium(.fiber)
        #expect(radio.backhaul.model.isEmpty)
        #expect(radio.changes().station == nil)

        let cleared = draft()
        cleared.setBackhaulMedium(nil)
        #expect(json(cleared.changes().station) == EditFixtures.normalized(#"{"backhaul":null}"#))
    }

    @Test func aStoredMicrowaveModelComesBackWithItsMediumButNotOnceCleared() {
        let microwave = station(extra: ["backhaul": ["medium": "microwave", "speedMbps": 500, "model": "ATN 910"]])
        let back = draft(microwave)
        back.setBackhaulMedium(.fiber)
        back.setBackhaulMedium(.microwave)
        #expect(back.backhaul.model == "ATN 910")
        #expect(back.changes().station == nil)

        let emptied = draft(microwave)
        emptied.setBackhaulModel("")
        emptied.setBackhaulMedium(.microwave)
        #expect(emptied.backhaul.model.isEmpty)
    }

    @Test func structureSendsEveryFieldWithTheNoteCapped() {
        let draft = draft()
        draft.setOwner(nil)
        draft.setStructureNote(String(repeating: "x", count: 200))

        let note = String(repeating: "x", count: 150)
        let expected = #"{"structure":{"type":"latticeTower","ownerId":null,"note":"\#(note)"}}"#
        #expect(json(draft.changes().location) == EditFixtures.normalized(expected))
        #expect(draft.changeCount(of: draft.changes()) == 1)
    }

    @Test func sectorsDeleteFirstThenUpdateAndCreate() throws {
        let draft = draft()
        draft.removeSector(try #require(draft.sectors.first { $0.sectorID == 11 }))
        draft.setAzimuth("360", forSectorID: "sector-12")
        draft.addSector(degrees: 45)

        let changes = draft.changes()
        let sectors = #"""
        [{"action":"delete","id":11},{"action":"update","id":12,"azimuth":null},{"action":"create","key":"s1","azimuth":45}]
        """#
        #expect(json(changes.sectors) == EditFixtures.normalized(sectors))
        #expect(json(changes.cells) == EditFixtures.normalized(#"[{"action":"update","id":1,"sectorId":null}]"#))
        #expect(draft.changeCount(of: changes) == 4)
    }

    @Test func typing360MeansOmniNotNorth() {
        let created = draft(EditFixtures.station(sectors: [(11, 0)]))
        created.addSector(degrees: 360)
        #expect(json(created.changes().sectors) == EditFixtures.normalized(#"[{"action":"create","key":"s1","azimuth":null}]"#))
        #expect(issue(created) == nil)

        let updated = draft(EditFixtures.station(sectors: [(11, 120)]))
        updated.setAzimuth("360", forSectorID: "sector-11")
        #expect(json(updated.changes().sectors) == EditFixtures.normalized(#"[{"action":"update","id":11,"azimuth":null}]"#))
    }

    @Test func aStoredOmniSectorShows360AndIsLeftAlone() {
        let draft = draft(EditFixtures.station(sectors: [(11, nil), (12, 0)]))

        #expect(draft.sectors.map(\.azimuth) == ["360", "0"])
        #expect(draft.changes().sectors == nil)
        #expect(issue(draft) == nil)
    }

    @Test func aBlankAzimuthIsRefusedRatherThanSentAsOmni() {
        let added = draft(EditFixtures.station(sectors: [(11, 0)]))
        added.addSector()
        #expect(issue(added) == "Enter an azimuth or remove the empty field.")

        let blanked = draft(EditFixtures.station(sectors: [(11, 0)]))
        blanked.setAzimuth(" ", forSectorID: "sector-11")
        #expect(issue(blanked) == "Enter an azimuth or remove the empty field.")
    }

    @Test func aNewCellNeedsABandAndItsRequiredIdentifiers() throws {
        let draft = draft()
        draft.addSector(degrees: 90)
        let sibling = draft.editingCopy(of: draft.newCell(rat: .lte))
        #expect(sibling.sectorRef == .existing(id: 11))
        #expect(sibling.bandID == 1)
        #expect(sibling.values[.tac] == "12345")
        let rules = catalog.cellRules(for: draft)

        var noBand = sibling
        noBand.bandID = nil
        noBand.values = [.tac: "12345"]
        #expect(!draft.canKeep(noBand, rules: rules))
        draft.saveCell(noBand)
        #expect(issue(draft) == "Choose a band for each new cell.")

        var partial = noBand
        partial.bandID = 2
        partial.values[.enbid] = "100001"
        #expect(!draft.canKeep(partial, rules: rules))
        draft.saveCell(partial)
        #expect(issue(draft) == "New LTE cells need CLID.")

        var complete = partial
        complete.sectorRef = .new(key: "s1")
        complete.values = [.tac: "12345", .enbid: "100001", .clid: "51", .pci: ""]
        #expect(draft.canKeep(complete, rules: rules))
        draft.saveCell(complete)
        #expect(issue(draft) == nil)
        let expected = #"""
        [{"action":"create","rat":"lte","bandId":2,"cellType":"macro","tac":12345,"enbid":100001,"clid":51,"sectorKey":"s1","supportsIot":false}]
        """#
        #expect(json(draft.changes().cells) == EditFixtures.normalized(expected))
        #expect(draft.derivedIdentity(of: complete)?.value == 25_600_307)
    }

    @Test func cellUpdatesCarryOnlyWhatChanged() throws {
        let draft = draft()
        var lte = try cell(draft, .lte)
        lte.bandID = 2
        lte.values[.pci] = "400"
        lte.isFlagOn = true

        draft.saveCell(lte)

        #expect(json(draft.changes().cells) == EditFixtures.normalized(#"[{"action":"update","id":1,"bandId":2,"pci":400,"supportsIot":true}]"#))
        let saved = try cell(draft, .lte)
        let untouched = try cell(draft, .nr)
        #expect(draft.isEdited(saved))
        #expect(!draft.isEdited(untouched))
    }

    @Test func switchingNrToNsaClearsWhatOnlySaHas() throws {
        let draft = draft()
        let nr = try cell(draft, .nr)
        var nsa = nr
        nsa.mode = .nsa
        nsa.isFlagOn = true

        draft.saveCell(nsa)

        let expected = #"[{"action":"update","id":2,"mode":"nsa","tac":null,"gnbid":null,"clid":null}]"#
        #expect(json(draft.changes().cells) == EditFixtures.normalized(expected))
        #expect(draft.derivedIdentity(of: nr)?.value == (123_456 << 12) | 1)
    }

    @Test func aRemovalProposalSendsOnlyTheNote() {
        let draft = draft()
        draft.setReviewerNote("  Dismantled in 2025 \n")
        draft.setSiteID("ignored")

        let expected = #"{"action":"delete","stationId":1862,"origin":"manual","note":"Dismantled in 2025"}"#
        draft.setAction(.delete)
        #expect(EditFixtures.encoded(draft.payload()) == EditFixtures.normalized(expected))
    }

    @Test func cellsOpenByTechnologyThenNsaThenBand() {
        func cell(_ id: Int, _ rat: Rat, band: Int, mode: String? = nil) -> EditJSON {
            var json: EditJSON = ["bandId": band, "band": EditFixtures.bands[band - 1]]
            if let mode { json["mode"] = mode }
            return EditFixtures.cell(id, rat, json)
        }
        let station = EditFixtures.station(cells: [cell(1, .lte, band: 2), cell(2, .lte, band: 1), cell(3, .nr, band: 3, mode: "nsa"), cell(4, .nr, band: 3, mode: "sa")])

        #expect(draft(station).cells.map(\.cellID) == [4, 3, 2, 1])
    }

    @Test func textLimitsCountUTF16UnitsAsTheServerDoes() {
        let draft = draft()
        let antenna = "📡"

        draft.setReviewerNote(String(repeating: "a", count: StationDraft.reviewerNoteMaxLength - 1) + antenna)
        draft.setCity(String(repeating: antenna, count: PlaceDraft.cityMaxLength))
        draft.setStructureNote(String(repeating: antenna, count: StructureDraft.noteMaxLength))
        draft.proposeOwner(String(repeating: antenna, count: StructureDraft.ownerNameMaxLength))

        #expect(draft.reviewerNote.utf16.count == StationDraft.reviewerNoteMaxLength - 1)
        #expect(draft.place.city.utf16.count == PlaceDraft.cityMaxLength)
        #expect(draft.place.structure.note.utf16.count == StructureDraft.noteMaxLength)
        #expect(draft.place.structure.ownerName?.utf16.count == StructureDraft.ownerNameMaxLength)
    }

    @Test func theCellSheetAddsACellOnlyWhenItCanBeSaved() {
        let draft = draft(EditFixtures.station())
        let rules = catalog.cellRules(for: draft)
        var gsm = draft.editingCopy(of: draft.newCell(rat: .gsm))
        gsm.bandID = 4
        gsm.values[.lac] = "53303"
        #expect(!draft.canKeep(gsm, rules: rules))

        gsm.values[.cid] = "20151"
        #expect(draft.canKeep(gsm, rules: rules))
        draft.saveCell(gsm)

        #expect(draft.changeCount(of: draft.changes()) == 1)
        #expect(json(draft.changes().cells) == EditFixtures.normalized(#"[{"action":"create","rat":"gsm","bandId":4,"cellType":"macro","lac":53303,"cid":20151}]"#))
    }
}

@Suite @MainActor
struct StationDraftAreaCodeTests {
    private static let lteA: EditJSON = ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 1, "pci": 342, "earfcn": 6200]
    private static let lteB: EditJSON = ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 2, "pci": 343]
    private static let nr: EditJSON = ["bandId": 3, "mode": "sa", "tac": 53303, "gnbid": 123_456, "gnbidLength": 24, "clid": 1]

    private func draft(_ cells: [EditJSON], sharedAreaCode: EditJSON? = nil) -> StationDraft {
        var poland = EditFixtures.poland
        if let sharedAreaCode {
            poland["conventions"] = ["defaultGnbidLength": 24, "sharedAreaCode": sharedAreaCode, "identifierPrefixes": [String: String]()]
        }
        return EditFixtures.draft(EditFixtures.station(cells: cells), catalog: EditFixtures.catalog(countries: [poland]))
    }

    private func json(_ value: (some Encodable)?) -> String? {
        value.map { EditFixtures.encoded($0) }
    }

    @Test func oneTacForEveryCellOfATechnology() throws {
        let draft = draft([EditFixtures.cell(1, .lte, Self.lteA), EditFixtures.cell(2, .lte, Self.lteB), EditFixtures.cell(3, .nr, Self.nr)])
        #expect(draft.form.sharedAreaValue(for: .lte) == "53303")
        #expect(draft.summary(of: try #require(draft.cells.first { $0.cellID == 1 })) == "eNBID 100\u{2003}CLID 1\u{2003}PCI 342")

        draft.setSharedAreaCode("53304", for: .lte)

        let expected = #"[{"action":"update","id":1,"tac":53304},{"action":"update","id":2,"tac":53304}]"#
        #expect(json(draft.changes().cells) == EditFixtures.normalized(expected))
    }

    @Test func differentTacsStayPerCellUntilUnified() {
        var lteC = Self.lteA
        lteC["clid"] = 3
        let draft = draft([
            EditFixtures.cell(1, .lte, Self.lteA),
            EditFixtures.cell(2, .lte, Self.lteB.merging(["tac": 600]) { _, new in new }),
            EditFixtures.cell(4, .lte, lteC),
        ])
        #expect(draft.form.sharedAreaValue(for: .lte) == nil)
        #expect(draft.form.distinctAreaCodeCount(of: .lte) == 2)

        draft.unifyAreaCode(.lte)

        #expect(draft.form.sharedAreaValue(for: .lte) == "53303")
        #expect(json(draft.changes().cells) == EditFixtures.normalized(#"[{"action":"update","id":2,"tac":53303}]"#))
    }

    @Test func countriesWithoutSharedTacsKeepEachCellsOwn() {
        let draft = draft([EditFixtures.cell(1, .lte, Self.lteA), EditFixtures.cell(2, .lte, Self.lteB)], sharedAreaCode: ["umts": true, "lte": false, "nr": true])

        #expect(draft.areaCodes[.lte] == .perCell)
        #expect(draft.form.sharedAreaValue(for: .lte) == nil)
        #expect(draft.cells.allSatisfy { $0.values[.tac] == "53303" })
    }

    @Test func theCellSheetSavesTheSharedTacWithTheCell() {
        let draft = draft([EditFixtures.cell(1, .lte, Self.lteA)])
        let rules = EditFixtures.catalog().cellRules(for: draft)
        var cell = draft.editingCopy(of: draft.newCell(rat: .lte))
        cell.values = [.tac: "", .enbid: "100", .clid: "3"]
        #expect(!draft.canKeep(cell, rules: rules))

        cell.values[.tac] = "53399"
        draft.saveCell(cell)

        #expect(draft.form.sharedAreaValue(for: .lte) == "53399")
        #expect(json(draft.changes().cells?.first) == EditFixtures.normalized(#"{"action":"update","id":1,"tac":53399}"#))
    }
}
