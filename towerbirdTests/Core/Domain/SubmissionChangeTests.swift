import Foundation
import Testing
@testable import towerbird

struct SubmissionChangeTests {
    private static func object(_ data: Data) throws -> NSObject {
        try #require(try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed) as? NSObject)
    }

    private static func expectBody(_ value: some Encodable, _ expected: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let encoded = try object(JSONEncoder().encode(value))
        let wanted = try object(Data(expected.utf8))
        #expect(encoded == wanted, sourceLocation: sourceLocation)
    }

    @Test
    func submissionsEncodeLeftOutClearedAndSetValues() throws {
        let change = SubmissionChange(
            action: .update,
            stationId: 9,
            edits: SubmissionChange.Edits(
                station: SubmissionChange.StationFields(siteId: .set("X1"), notes: .cleared),
                sectors: [.create(key: "s1", azimuth: nil)],
                cells: [
                    SubmissionChange.CellChange(action: .create, rat: .lte, values: [.tac: .set(100), .pci: .cleared], sector: .set(.new(key: "s1"))),
                ]
            )
        )
        try Self.expectBody(change, #"""
        {"action":"update","stationId":9,"origin":"manual","station":{"siteId":"X1","notes":null},
         "sectors":[{"action":"create","key":"s1","azimuth":null}],
         "cells":[{"action":"create","rat":"lte","tac":100,"pci":null,"sectorKey":"s1"}]}
        """#)
    }

    @Test
    func aCellClearsItsNoteAndListsEveryNetworkAndAProposedOwnerGoesWithoutAnId() throws {
        let change = SubmissionChange(
            action: .update,
            stationId: 9,
            edits: SubmissionChange.Edits(
                location: SubmissionChange.LocationFields(structure: .init(type: nil, ownerId: nil, ownerName: "Nowa Wieza", note: nil)),
                cells: [
                    SubmissionChange.CellChange(action: .update, id: 1, plmns: ["26003", "26002"], notes: .cleared),
                    SubmissionChange.CellChange(action: .update, id: 2, bandId: 3),
                ]
            )
        )
        try Self.expectBody(change, #"""
        {"action":"update","stationId":9,"origin":"manual",
         "location":{"structure":{"type":null,"ownerName":"Nowa Wieza","note":null}},
         "cells":[{"action":"update","id":1,"notes":null,"plmns":["26003","26002"]},{"action":"update","id":2,"bandId":3}]}
        """#)
    }

    @Test
    func aNewStationLeavesOutTheStationIdAndSendsAnUnknownNodeAsNull() throws {
        let change = SubmissionChange(
            action: .create,
            stationId: nil,
            edits: SubmissionChange.Edits(
                station: SubmissionChange.StationFields(operatorId: 3, siteId: .set("X1")),
                location: SubmissionChange.LocationFields(latitude: 50.25, longitude: 19.0125),
                cells: [
                    SubmissionChange.CellChange(action: .create, rat: .lte, bandId: 12, values: [.tac: .set(4321), .enbid: .cleared, .clid: .cleared]),
                ]
            )
        )
        try Self.expectBody(change, #"""
        {"action":"create","origin":"manual","station":{"siteId":"X1","operatorId":3},
         "location":{"latitude":50.25,"longitude":19.0125},
         "cells":[{"action":"create","rat":"lte","bandId":12,"tac":4321,"enbid":null,"clid":null}]}
        """#)
    }

    @Test
    func locationChangesEncodeTheMoveAndLeaveOutWhatIsUnchanged() throws {
        let change = SubmissionChange(
            action: .update,
            stationId: 9,
            edits: SubmissionChange.Edits(
                location: SubmissionChange.LocationFields(
                    latitude: 50.25,
                    longitude: 19.0125,
                    move: .location,
                    city: .set("Katowice"),
                    address: .cleared,
                    structure: .init(type: "mast", ownerId: nil, note: nil)
                )
            )
        )
        try Self.expectBody(change, #"""
        {"action":"update","stationId":9,"origin":"manual","location":{"latitude":50.25,"longitude":19.0125,
         "move":"location","city":"Katowice","address":null,"structure":{"type":"mast","ownerId":null,"note":null}}}
        """#)
    }

    @Test
    func identifierChangesEncodeNullAsRemoval() throws {
        let change = SubmissionChange(
            action: .update,
            stationId: 9,
            edits: SubmissionChange.Edits(
                station: SubmissionChange.StationFields(identifiers: [
                    .init(kind: .networksId, value: "32008"),
                    .init(kind: .operatorName, value: nil),
                ])
            )
        )
        try Self.expectBody(change, #"""
        {"action":"update","stationId":9,"origin":"manual","station":{"identifiers":
         [{"kind":"networksId","value":"32008"},{"kind":"operatorName","value":null}]}}
        """#)
    }

    @Test
    func sectorsCellSectorsFlagsAndBackhaulEncodeAsTheServerReadsThem() throws {
        let change = SubmissionChange(
            action: .update,
            stationId: 9,
            edits: SubmissionChange.Edits(
                station: SubmissionChange.StationFields(
                    hostStationId: .cleared,
                    backhaul: .set(.init(medium: "fiber", speedMbps: nil, model: "X"))
                ),
                sectors: [.update(id: 5, azimuth: 140), .delete(id: 6)],
                cells: [
                    SubmissionChange.CellChange(action: .update, id: 1, sector: .set(.existing(id: 5)), flags: [.supportsIot: true]),
                    SubmissionChange.CellChange(action: .update, id: 2, sector: .cleared),
                    SubmissionChange.CellChange(action: .delete, id: 3),
                ]
            ),
            note: "Seen on site"
        )
        try Self.expectBody(change, #"""
        {"action":"update","stationId":9,"origin":"manual","note":"Seen on site",
         "station":{"hostStationId":null,"backhaul":{"medium":"fiber","speedMbps":null,"model":"X"}},
         "sectors":[{"action":"update","id":5,"azimuth":140},{"action":"delete","id":6}],
         "cells":[{"action":"update","id":1,"sectorId":5,"supportsIot":true},{"action":"update","id":2,"sectorId":null},{"action":"delete","id":3}]}
        """#)
    }

    @Test
    func emptyPartsReportEmpty() {
        #expect(SubmissionChange.StationFields().isEmpty)
        #expect(!SubmissionChange.StationFields(notes: .cleared).isEmpty)
        #expect(SubmissionChange.LocationFields().isEmpty)
        #expect(!SubmissionChange.CellChange(action: .update, id: 1).hasFields)
        #expect(SubmissionChange.CellChange(action: .update, id: 1, plmns: []).hasFields)
    }

    @Test
    func photoPicksAreWrittenAsTheContractAllowsEachAction() throws {
        let picks = SubmissionPhotoPicks(selectIds: ["a", "b"], removeIds: ["b", "c"], mainPhotoId: "x")
        func body(_ action: Submission.Action) throws -> String? {
            guard let allowed = picks.allowed(for: action) else { return nil }
            let change = SubmissionChange(action: action, stationId: 9, photos: SubmissionPhotosInput(picks: allowed, uploadCount: 2))
            let encoded = try #require(try Self.object(JSONEncoder().encode(change)) as? NSDictionary)
            let photos = try #require(encoded["photos"] as? NSObject)
            return String(decoding: try JSONSerialization.data(withJSONObject: photos, options: .sortedKeys), as: UTF8.self)
        }

        #expect(
            try body(.update) == #"{"mainPhotoId":"x","removeIds":["c"],"selectIds":["a","b","x"],"uploadCount":2}"#,
            "an update removes only photos it doesn't select, and its main photo is selected"
        )
        #expect(try body(.create) == #"{"mainPhotoId":"x","selectIds":["a","b","x"],"uploadCount":2}"#, "a new station removes nothing")
        #expect(try body(.delete) == nil, "a removal carries no photos")
    }

    @Test
    func aMainPhotoTheStationAlreadyShowsIsSelectedToo() throws {
        let allowed = try #require(SubmissionPhotoPicks(mainPhotoId: "shown").allowed(for: .update))
        try Self.expectBody(SubmissionPhotosInput(picks: allowed, uploadCount: 0), #"{"selectIds":["shown"],"mainPhotoId":"shown"}"#)
        let selected = try #require(SubmissionPhotoPicks(selectIds: ["a"], mainPhotoId: "a").allowed(for: .update))
        try Self.expectBody(SubmissionPhotosInput(picks: selected, uploadCount: 0), #"{"selectIds":["a"],"mainPhotoId":"a"}"#)
    }

    @Test
    func noPhotoChangeSendsNoPhotos() throws {
        let change = SubmissionChange(action: .update, stationId: 9, photos: SubmissionPhotosInput(picks: SubmissionPhotoPicks(), uploadCount: 0))
        try Self.expectBody(change, #"{"action":"update","stationId":9,"origin":"manual"}"#)
    }

    @Test
    func picksCompareAsSets() {
        let picks = SubmissionPhotoPicks(selectIds: ["a", "b"], removeIds: ["c"], mainPhotoId: "a")
        #expect(picks.isSame(as: SubmissionPhotoPicks(selectIds: ["b", "a"], removeIds: ["c"], mainPhotoId: "a")))
        #expect(!picks.isSame(as: SubmissionPhotoPicks(selectIds: ["a", "b"], removeIds: ["c"], mainPhotoId: "b")))
        #expect(SubmissionPhotoPicks().isEmpty)
    }

    @Test
    func aPatchReplacesPicksWithoutAnUploadCountAndCanClearThem() throws {
        let removal = SubmissionPatch(edits: .init(), replaced: [], note: nil, photos: SubmissionPhotoPicks(removeIds: ["c"]))
        try Self.expectBody(removal, #"{"photos":{"selectIds":[],"removeIds":["c"]}}"#)
        let cleared = SubmissionPatch(edits: .init(), replaced: [], note: nil, photos: SubmissionPhotoPicks())
        try Self.expectBody(cleared, #"{"photos":{"selectIds":[],"removeIds":[]}}"#)
        #expect(!cleared.isEmpty)
        #expect(SubmissionPatch(edits: .init(), replaced: [], note: nil).isEmpty)
    }

    @Test
    func aSubmissionPatchSendsTheReplacedPartsEmptyWhenNothingIsLeft() throws {
        let edits = SubmissionChange.Edits(
            station: SubmissionChange.StationFields(notes: .set("Edited")),
            sectors: [.update(id: 5, azimuth: 140)]
        )
        let patch = SubmissionPatch(edits: edits, replaced: [.station, .cells], note: .cleared)
        try Self.expectBody(patch, #"{"station":{"notes":"Edited"},"cells":[],"note":null}"#)
        let emptyLocation = SubmissionPatch(edits: .init(), replaced: [.location, .station], note: nil)
        try Self.expectBody(emptyLocation, #"{"station":{},"location":{}}"#)
    }

    @Test
    func onlyChangedPartsAreReplaced() {
        let stored = SubmissionChange.Edits(
            station: SubmissionChange.StationFields(siteId: .set("X1")),
            sectors: [.create(key: "s1", azimuth: 90)],
            cells: [SubmissionChange.CellChange(action: .create, rat: .lte, values: [.tac: .set(1), .pci: .set(2), .earfcn: .cleared])]
        )
        #expect(SubmissionPatch.replacedParts(stored, comparedWith: stored).isEmpty)

        var edited = stored
        edited.station = SubmissionChange.StationFields(siteId: .set("X2"))
        #expect(SubmissionPatch.replacedParts(edited, comparedWith: stored) == [.station])

        var emptied = stored
        emptied.sectors = []
        #expect(SubmissionPatch.replacedParts(emptied, comparedWith: stored) == [.sectors])
        #expect(SubmissionPatch.replacedParts(emptied, comparedWith: SubmissionChange.Edits(sectors: nil)) == [.station, .cells])
        #expect(SubmissionPatch.replacedParts(stored, comparedWith: SubmissionChange.Edits()) == Set(SubmissionPatch.Part.allCases).subtracting([.location]))
    }
}
