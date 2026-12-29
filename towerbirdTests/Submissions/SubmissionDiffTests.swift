import Foundation
import Testing
@testable import towerbird

@MainActor
struct SubmissionDiffTests {
    private typealias Fixtures = StationTestFixtures

    private let catalog: Catalog

    init() throws {
        catalog = try Fixtures.catalog()
    }

    private func diff(_ submission: [String: Any], live: [String: Any]?, catalog: Catalog? = nil, uploaded: [[String: Any]]? = nil) throws -> SubmissionDiff {
        let decoded: Submission = try Fixtures.decode(submission)
        let station: Station? = try live.map { try Fixtures.decode($0) }
        let photos: [SubmissionPhoto]? = try uploaded.map { try Fixtures.decode($0) }
        return SubmissionDiff(submission: decoded, live: station, catalog: catalog ?? self.catalog, units: .metric, uploadedPhotos: photos)
    }

    private func diff(changes: [String: Any], live: [String: Any]?, catalog: Catalog? = nil) throws -> SubmissionDiff {
        try diff(Fixtures.submission(changes: changes), live: live, catalog: catalog)
    }

    private func edit(_ field: FieldDiff) -> (from: String?, to: String?)? {
        guard case let .edit(from, to) = field.change else { return nil }
        return (from, to)
    }

    private func proposal(_ field: FieldDiff) -> String? {
        guard case let .proposal(value) = field.change else { return nil }
        return value
    }

    private var sharedStation: [String: Any] {
        Fixtures.station(cells: [Fixtures.cell(10, "lte", band: 1, ["plmns": ["26003", "26006"], "notes": "Roof"])])
    }

    private func networksUpdate(_ networks: [String]?) -> [String: Any] {
        var cell: [String: Any] = ["changeId": 1, "action": "update", "id": 10, "rat": "lte", "bandId": 1, "notes": "Roof"]
        if let networks { cell["extraPlmns"] = networks }
        return cell
    }

    private func cellFields(_ diff: SubmissionDiff) -> [FieldDiff] {
        diff.cellGroups.flatMap(\.rows).flatMap(\.changedFields)
    }

    @Test func anUpdateComparesTheNetworksBesidesTheOwners() throws {
        let changed = try #require(cellFields(diff(changes: ["cells": [networksUpdate(["26002", "26006"])]], live: sharedStation)).first)
        #expect(changed.label == FieldText.label(for: "extraPlmns"))
        #expect(edit(changed)?.from == "Play")
        #expect(edit(changed)?.to == "T-Mobile, Play")

        let cleared = try cellFields(diff(changes: ["cells": [networksUpdate([])]], live: sharedStation))
        #expect(cleared.count == 1)
        #expect(cleared.first.flatMap(edit)?.from == "Play")
        #expect(cleared.first.flatMap(edit)?.to == String(localized: "None"))

        #expect(try cellFields(diff(changes: ["cells": [networksUpdate(["26006"])]], live: sharedStation)).isEmpty)
        #expect(try cellFields(diff(changes: ["cells": [networksUpdate(nil)]], live: sharedStation)).isEmpty, "a list left out keeps the stored one")
        #expect(try cellFields(diff(changes: ["cells": [networksUpdate(["26003", "26006"])]], live: sharedStation)).isEmpty, "the owner's network listed too")
    }

    @Test func anUpdateWithoutACellTypeRemovesTheStoredOne() throws {
        let entry: [String: Any] = ["changeId": 1, "action": "update", "id": 10, "rat": "lte", "bandId": 1, "cellType": NSNull()]
        let typed = Fixtures.station(cells: [Fixtures.cell(10, "lte", band: 1, ["cellType": "micro"])])
        let untyped = Fixtures.station(cells: [Fixtures.cell(10, "lte", band: 1)])

        let removed = try cellFields(diff(changes: ["cells": [entry]], live: typed))
        #expect(removed.map(\.label) == [FieldText.label(for: "cellType")])
        #expect(removed.first.flatMap(edit)?.from == CellType.micro.title)
        #expect(removed.first.flatMap(edit)?.to == nil)

        #expect(try cellFields(diff(changes: ["cells": [entry]], live: untyped)).isEmpty)

        let row = try #require(diff(changes: ["cells": [entry]], live: nil).cellGroups.first?.rows.first)
        #expect(!row.proposedFields.map(\.label).contains(FieldText.label(for: "cellType")))
    }

    @Test func networksWithTheSameNameAreToldApartByTheirCodes() throws {
        let catalog = try Fixtures.catalog(playPlmns: ["26006", "26007"])

        let changed = try #require(cellFields(diff(changes: ["cells": [networksUpdate(["26006", "26007"])]], live: sharedStation, catalog: catalog)).first)
        #expect(edit(changed)?.from == "Play 26006")
        #expect(edit(changed)?.to == "Play 26006, Play 26007")
    }

    @Test func aProposedOperatorTheCatalogLacksIsNotReadAsTheCurrentOne() throws {
        let changes: [String: Any] = ["station": ["operatorId": 99], "cells": [networksUpdate(["26002", "26003"])]]

        let fields = try cellFields(diff(changes: changes, live: sharedStation))
        #expect(fields.count == 1)
        #expect(fields.first.flatMap(edit)?.to == "T-Mobile, Orange")
    }

    @Test func aHostStationReadsAsItsNumberAndClearedReadsAsNone() throws {
        let hosted = Fixtures.station(hostStationID: 77)

        let changed = try diff(changes: ["station": ["hostStationId": 88]], live: hosted).station
        #expect(changed.count == 1)
        #expect(changed.first?.label == FieldText.label(for: "hostStationId"))
        #expect(changed.first.flatMap(edit)?.from == "#77")
        #expect(changed.first.flatMap(edit)?.to == "#88")

        let cleared = try diff(changes: ["station": ["hostStationId": NSNull()]], live: hosted).station
        #expect(cleared.count == 1)
        #expect(cleared.first.flatMap(edit)?.from == "#77")
        #expect(cleared.first.flatMap(edit)?.to == nil)
    }

    @Test func aNameRemovedWithTheOperatorKeepsTheOldOperatorsLabel() throws {
        let named = Fixtures.station(identifiers: [["kind": "operatorName", "value": "Town_1862"]])
        let changes: [String: Any] = [
            "station": ["operatorId": Fixtures.tMobile, "identifiers": [["kind": "operatorName", "value": NSNull()]]],
        ]

        let fields = try diff(changes: changes, live: named).station
        try #require(fields.count == 2)
        #expect(edit(fields[0])?.from == "Orange")
        #expect(edit(fields[0])?.to == "T-Mobile")
        #expect(fields[1].label == StationIdentifierKind.operatorName.label(operator: "OPL"))
        #expect(edit(fields[1])?.from == "Town_1862")
        #expect(edit(fields[1])?.to == nil)
    }

    @Test func cellsGoByBandFromTheLowestThenByCell() throws {
        let live = Fixtures.station(cells: [Fixtures.cell(10, "lte", band: 1, ["enbid": 100, "clid": 2])])
        func added(_ changeID: Int, band: Int, clid: Int) -> [String: Any] {
            ["changeId": changeID, "action": "create", "rat": "lte", "bandId": band, "enbid": 100, "clid": clid]
        }
        let cells: [[String: Any]] = [
            added(1, band: 2, clid: 4),
            ["changeId": 2, "action": "delete", "id": 10],
            added(3, band: 2, clid: 3),
            added(4, band: 1, clid: 1),
        ]

        let groups = try diff(changes: ["cells": cells], live: live).cellGroups
        #expect(groups.map(\.rat) == [.lte])
        #expect(groups.first?.rows.map(\.id) == [4, 2, 3, 1])
    }

    @Test func nsaCellsGoByTheAzimuthTheSubmissionProposes() throws {
        func nsa(_ id: Int, sector: Int) -> [String: Any] {
            Fixtures.cell(id, "nr", band: 3, ["sectorId": sector, "mode": "nsa", "pci": id])
        }
        let live = Fixtures.station(cells: [nsa(1, sector: 11), nsa(2, sector: 12)], sectors: [Fixtures.sector(11, 0), Fixtures.sector(12, 120)])
        let noted: [[String: Any]] = [(1, 11), (2, 12)].map { id, sector in
            ["changeId": id, "action": "update", "id": id, "sectorId": sector, "notes": "Roof"]
        }
        let changes: [String: Any] = ["sectors": [["action": "update", "id": 11, "azimuth": 240]], "cells": noted]

        let groups = try diff(changes: changes, live: live).cellGroups
        #expect(groups.first?.rows.map(\.id) == [2, 1])
    }

    @Test func aClearedNumberNoLongerPlacesItsCell() throws {
        func lte(_ id: Int, clid: Int) -> [String: Any] {
            Fixtures.cell(id, "lte", band: 1, ["enbid": 100, "clid": clid])
        }
        let live = Fixtures.station(cells: [lte(1, clid: 1), lte(2, clid: 2)])
        let cells: [[String: Any]] = [
            ["changeId": 1, "action": "update", "id": 1, "notes": "Roof"],
            ["changeId": 2, "action": "update", "id": 2, "clid": NSNull()],
        ]

        let groups = try diff(changes: ["cells": cells], live: live).cellGroups
        #expect(groups.first?.rows.map(\.id) == [2, 1])
    }

    private var liveForUpdate: [String: Any] {
        Fixtures.station(
            cells: [Fixtures.cell(10, "lte", band: 1, ["sectorId": 100, "tac": 1000, "enbid": 232008, "clid": 1, "pci": 10])],
            sectors: [Fixtures.sector(100, 120), Fixtures.sector(101, 240)],
            notes: "Old note"
        )
    }

    private func lteUpdate(pci: Int) -> [String: Any] {
        ["changeId": 1, "action": "update", "id": 10, "rat": "lte", "bandId": 1, "tac": 1000, "enbid": 232008, "clid": 1, "pci": pci]
    }

    private var update: [String: Any] {
        [
            "station": ["siteId": "1862", "notes": "New note"],
            "sectors": [["action": "update", "id": 100, "azimuth": 140]],
            "cells": [lteUpdate(pci: 11)],
        ]
    }

    @Test func aPendingUpdateShowsOnlyWhatChangesAgainstTheStation() throws {
        let submission: Submission = try Fixtures.decode(Fixtures.submission(changes: update))
        #expect(submission.comparesWithStation)
        #expect(catalog.title(for: submission) == "Orange 1862")

        let diff = try diff(changes: update, live: liveForUpdate)
        #expect(diff.isCompared)
        #expect(!diff.isEmpty)

        try #require(diff.station.count == 1, "an unchanged station ID is left out")
        #expect(diff.station[0].label == FieldText.label(for: "notes"))
        #expect(edit(diff.station[0])?.from == "Old note")
        #expect(edit(diff.station[0])?.to == "New note")

        let sector = try #require(diff.sectors.first)
        #expect(diff.sectors.count == 1)
        #expect(edit(sector.change)?.from == "120°")
        #expect(edit(sector.change)?.to == "140°")
        #expect(sector.bands.map(\.rat) == [.lte], "the band chips of the cells on it")

        let row = try #require(diff.cellGroups.first?.rows.first)
        #expect(diff.cellGroups.map(\.rat) == [.lte])
        #expect(row.kind == .changed)
        #expect(row.title.hasSuffix("CLID 1"))
        #expect(row.changedFields.map(\.label) == ["PCI"])
        #expect(edit(row.changedFields[0])?.from == "10")
        #expect(edit(row.changedFields[0])?.to == "11")
    }

    @Test func anApprovedUpdateShowsWhatItHeld() throws {
        let submission: Submission = try Fixtures.decode(Fixtures.submission(status: "accepted", changes: update))
        #expect(!submission.comparesWithStation, "the station isn't loaded")

        let diff = try diff(Fixtures.submission(status: "accepted", changes: update), live: nil)
        #expect(!diff.isCompared)
        #expect(diff.station.map(proposal) == ["1862", "New note"])
        let row = try #require(diff.cellGroups.first?.rows.first)
        #expect(row.proposedFields.map(\.label) == ["TAC", "eNBID", "CLID", "PCI"], "every value the cell will have")
    }

    @Test func anUpdateMatchingTheStationSaysItChangesNothing() throws {
        let same: [String: Any] = ["station": ["notes": "Old note"], "cells": [lteUpdate(pci: 10)]]

        let diff = try diff(changes: same, live: liveForUpdate)
        #expect(diff.isEmpty)
    }

    @Test func photoLinesCountAnnouncedPhotosAndShowTheOnesThatArrived() throws {
        func photo(_ id: String, isMain: Bool = false) -> [String: Any] {
            ["id": id, "urls": ["thumb": "t/\(id)", "display": "d/\(id)"], "isMain": isMain]
        }
        let photos: [String: Any] = ["announcedCount": 3, "uploadedCount": 2, "selected": [photo("s1")], "removed": [photo("r1")]]
        let submission = Fixtures.submission(status: "accepted", changes: ["photos": photos], createdAt: APIDate.string(.now))

        let lines = try diff(submission, live: nil, uploaded: [photo("u1", isMain: true), photo("u2")]).photoLines

        #expect(lines.map(\.kind) == [.uploaded, .pending, .selected, .removed, .main])
        #expect(lines.first?.text.contains("3") == true)
        #expect(lines.dropFirst().first?.text.contains("1") == true)
        #expect(lines.first?.thumbs.map(\.id) == ["u1", "u2"])
        #expect(lines.last?.thumbs.map(\.id) == ["u1"])
    }
}
