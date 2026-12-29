import Foundation
import Testing
@testable import towerbird

@Suite @MainActor
struct SubmissionReopeningTests {
    private let catalog = EditFixtures.catalog()

    private func submission(action: String = "update", _ changes: EditJSON) -> Submission {
        var json: EditJSON = ["id": "s1", "action": action, "status": "pending", "changes": changes]
        if action != "create" { json["stationId"] = 1862 }
        return EditFixtures.decode(Submission.self, json)
    }

    @Test func aReopenedSubmissionSavesOnlyThePartsTheUserChanged() {
        let live = EditFixtures.station(sectors: [(11, 0)], extra: ["notes": "Roof"])
        let (draft, editing) = StationDraft.reopening(submission(["station": ["notes": "Mast"], "sectors": [["action": "update", "id": 11, "azimuth": 120]]]), live: live, catalog: catalog)

        #expect(draft.notes == "Mast")
        #expect(draft.sectors.map(\.azimuth) == ["120"])
        #expect(!draft.isTouched)
        #expect(draft.submissionPatch(editing).isEmpty)

        draft.setSiteID("1001B")

        #expect(draft.isTouched)
        #expect(draft.submissionPatch(editing).replaced == [.station])
    }

    @Test func aProposedCellKeepsOnlyTheNetworksBesidesTheOwners() throws {
        let live = EditFixtures.station(sectors: [(11, 0)])
        let cell: EditJSON = ["changeId": 1, "action": "create", "rat": "lte", "bandId": 1, "tac": 1, "extraPlmns": [EditFixtures.orangePlmn, EditFixtures.tMobilePlmn]]
        let draft = StationDraft.reopening(submission(["cells": [cell]]), live: live, catalog: catalog).draft

        #expect(try #require(draft.cells.first).extraPlmns == [EditFixtures.tMobilePlmn])
    }

    @Test func aProposedNewStationSendsItsRegionUnlessItIsTheOneAtItsPoint() {
        let proposal = submission(action: "create", [
            "station": ["operatorId": EditFixtures.orangeID],
            "location": [
                "latitude": 50.24, "longitude": 19.02, "regionId": 12, "city": "Katowice",
                "structure": ["type": "mast", "ownerId": 9],
            ] as EditJSON,
        ])
        func reopened(_ answer: RegionAnswer) -> StationDraft {
            let (draft, editing) = StationDraft.reopening(proposal, live: nil, catalog: catalog, regionAnswer: answer)
            #expect(draft.submissionPatch(editing).isEmpty)
            return draft
        }
        func sentLocation(_ draft: StationDraft) -> String? {
            draft.changes().location.map { EditFixtures.encoded($0) }
        }
        let withoutRegion = #"{"latitude":50.24,"longitude":19.02,"city":"Katowice","structure":{"type":"mast","ownerId":9,"note":null}}"#
        let withRegion = #"{"latitude":50.24,"longitude":19.02,"regionId":12,"city":"Katowice","structure":{"type":"mast","ownerId":9,"note":null}}"#

        #expect(sentLocation(reopened(.found(catalog.region(12)))) == EditFixtures.normalized(withoutRegion))
        #expect(sentLocation(reopened(.found(catalog.region(13)))) == EditFixtures.normalized(withRegion))
        #expect(sentLocation(reopened(.unknown)) == EditFixtures.normalized(withRegion))
    }

    @Test func undoingAProposedStructureSendsTheLiveOne() {
        var location = EditFixtures.location
        location["structure"] = ["type": "latticeTower", "owner": ["id": 9, "countryCode": "PL", "name": "Example Towers"], "note": "Mast"] as EditJSON
        let proposal = submission(["location": ["structure": ["type": "mast", "ownerId": 9, "note": "Mast"]]])
        let (draft, editing) = StationDraft.reopening(proposal, live: EditFixtures.station(location: location), catalog: catalog)
        #expect(draft.place.structure.type?.rawValue == "mast")
        #expect(draft.submissionPatch(editing).isEmpty)

        draft.setStructureType(StructureType(rawValue: "latticeTower"))

        #expect(draft.changes().location == nil)
        let expected = #"{"location":{"structure":{"type":"latticeTower","ownerId":9,"note":"Mast"}}}"#
        #expect(EditFixtures.encoded(draft.submissionPatch(editing)) == EditFixtures.normalized(expected))
    }

    @Test func aProposedBackhaulReplacesOrClearsTheLiveOne() {
        let live = EditFixtures.station(extra: ["backhaul": ["medium": "fiber", "speedMbps": 10_000]])

        let radio = StationDraft.reopening(submission(["station": ["backhaul": ["medium": "microwave", "speedMbps": 500, "model": "ATN 910"]]]), live: live, catalog: catalog)
        #expect(radio.draft.backhaul == BackhaulDraft(medium: .microwave, speed: "500", model: "ATN 910"))
        #expect(radio.draft.submissionPatch(radio.editing).isEmpty)

        let cleared = StationDraft.reopening(submission(["station": ["backhaul": NSNull()]]), live: live, catalog: catalog)
        #expect(cleared.draft.backhaul == BackhaulDraft())
        #expect(cleared.draft.changes().station.map { EditFixtures.encoded($0) } == EditFixtures.normalized(#"{"backhaul":null}"#))
        #expect(cleared.draft.submissionPatch(cleared.editing).isEmpty)
    }

    @Test func proposedCellsAndSectorsAreSentBackAsTheyWere() throws {
        let proposal = submission([
            "sectors": [["action": "create", "key": "s1", "azimuth": 240]],
            "cells": [
                [
                    "changeId": 1, "action": "create", "rat": "nr", "mode": "sa", "bandId": 3, "cellType": "micro", "sectorKey": "s1",
                    "tac": 1, "gnbid": 5, "gnbidLength": 24, "clid": 2, "pci": 7, "supportsRedCap": true, "notes": "Roof",
                ] as EditJSON,
                ["changeId": 2, "action": "create", "rat": "lte", "tac": 1] as EditJSON,
            ],
        ])
        let (draft, editing) = StationDraft.reopening(proposal, live: EditFixtures.station(sectors: [(11, 0)]), catalog: catalog)
        let changes = draft.changes()

        #expect(EditFixtures.encoded(try #require(changes.sectors)) == EditFixtures.normalized(#"[{"action":"create","key":"s1","azimuth":240}]"#))
        let cells = #"""
        [{"action":"create","rat":"nr","mode":"sa","bandId":3,"cellType":"micro","sectorKey":"s1","tac":1,"gnbid":5,"gnbidLength":24,"clid":2,"pci":7,"supportsRedCap":true,"notes":"Roof"},
         {"action":"create","rat":"lte","cellType":"macro","tac":1,"enbid":null,"clid":null,"supportsIot":false}]
        """#
        #expect(EditFixtures.encoded(try #require(changes.cells)) == EditFixtures.normalized(cells))
        #expect(draft.submissionPatch(editing).isEmpty)
    }
}
