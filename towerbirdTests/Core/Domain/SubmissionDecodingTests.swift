import Foundation
import Testing
@testable import towerbird

struct SubmissionDecodingTests {
    private static let page = #"""
    {"data":[{"id":"0b0c3f6e-1111-4a6b-9c1d-2e3f4a5b6c7d","action":"update","status":"accepted","origin":"manual",
      "stationId":1862,"countryCode":"PL","note":"Checked on site","reviewNote":" ","submitter":null,
      "reviewer":{"id":"7d6c5b4a-0000-4000-8000-000000000001","username":"ed","name":"Editor","image":null},
      "createdAt":"2026-11-08T10:00:00.000Z","updatedAt":"2026-11-09T10:00:00.000Z","reviewedAt":"2026-11-09T10:00:00.000Z",
      "changes":{
        "station":{"siteId":"1862A","notes":null,"identifiers":[{"kind":"networksName","value":null}],
          "backhaul":{"medium":"fiber","speedMbps":null},"futureField":1},
        "location":{"latitude":50.24,"longitude":19.02,"move":"location","city":"Katowice",
          "structure":{"type":"rooftop","ownerId":null,"ownerName":"Nowa Wieza"}},
        "sectors":[{"action":"create","id":null,"key":"s1","azimuth":null},{"action":null,"id":5,"key":"s2","azimuth":120}],
        "cells":[
          {"changeId":11,"action":"update","id":40,"rat":"nr","bandId":3,"sectorId":null,"sectorKey":"s1","isSectorCleared":false,
           "cellType":"macro","notes":null,"isConfirmed":false,"extraPlmns":["26002"],"mode":"sa","tac":1000,"gnbid":4294967295,
           "gnbidLength":32,"clid":1,"pci":20,"arfcn":null,"supportsRedCap":true},
          {"changeId":12,"action":"delete","id":41,"rat":null,"bandId":null,"sectorId":null,"sectorKey":null,
           "isSectorCleared":false,"cellType":null,"notes":null,"isConfirmed":false,"extraPlmns":null},
          {"changeId":13,"action":"rename","id":42}
        ],
        "photos":{"announcedCount":2,"uploadedCount":1,"selected":[{"id":"p2","urls":{"thumb":"/t.webp","display":"/d.webp"},"isMain":true}],
          "removed":[{"id":"p1"}]}},
      "station":{"id":1862,"siteId":"1862","nodeName":null,"operatorId":6,"locationId":501,"hostStationId":null,
        "status":"active","isConfirmed":true,"notes":null,"identifiers":[],"createdAt":"2026-01-01T00:00:00Z",
        "updatedAt":"2026-01-01T00:00:00Z","statusChangedAt":"2026-01-01T00:00:00Z",
        "location":{"id":501,"countryCode":"PL","regionId":12,"city":"Katowice","address":"ul. Francuska 101",
          "latitude":50.24,"longitude":19.02}}}],
     "paging":{"limit":25,"nextCursor":"next"}}
    """#

    @Test
    func submissionsDecodeWhatTheyProposeAndTheStationAsItIs() throws {
        let page = try decoded(Page<Submission>.self, Self.page)
        let submission = try #require(page.data.first)

        #expect(page.paging?.nextCursor == "next")
        #expect(submission.action == .update)
        #expect(submission.status == .accepted)
        #expect(submission.note == "Checked on site")
        #expect(submission.reviewNote == nil, "a blank review note is no note")
        #expect(submission.reviewer?.displayName == "Editor")
        #expect(submission.reviewedAt == Date(timeIntervalSince1970: 1_794_218_400))
        #expect(submission.station?.displayID == "1862")
        #expect(submission.operatorId == 6)
        #expect(submission.station?.location?.address == "ul. Francuska 101")
        #expect(submission.proposedSiteID == "1862A")
        #expect(!submission.comparesWithStation)
    }

    @Test
    func theProposedStationKeepsSetClearedAndLeftOutApart() throws {
        let submission = try #require(try decoded(Page<Submission>.self, Self.page).data.first)
        let station = try #require(submission.changes.station)

        #expect(station.siteId?.value == "1862A")
        #expect(station.notes?.isCleared == true)
        #expect(station.hostStationId == nil, "a key left out is unchanged")
        #expect(station.identifiers?.map(\.kind) == ["networksName"])
        #expect(station.identifiers?.first?.value == nil)
        let backhaul = try #require(station.backhaul?.value)
        #expect(backhaul.medium?.value == "fiber")
        #expect(backhaul.speedMbps?.isCleared == true)
        #expect(backhaul.model == nil, "a key left out is unchanged")

        let location = try #require(submission.changes.location)
        #expect(location.latitude == 50.24 && location.longitude == 19.02)
        #expect(location.move == .location)
        #expect(location.city?.value == "Katowice")
        #expect(location.address == nil)
        #expect(location.structure?.type?.value == "rooftop")
        #expect(location.structure?.ownerId?.isCleared == true)
        #expect(location.structure?.ownerName == "Nowa Wieza")
    }

    @Test
    func sectorsAndCellsKeepWhatTheyProposeAndSkipUnknownActions() throws {
        let changes = try #require(try decoded(Page<Submission>.self, Self.page).data.first).changes

        #expect(changes.sectors.map(\.key) == ["s1", "s2"])
        #expect(changes.sectors[0].action == .create)
        #expect(changes.sectors[0].azimuth == nil, "omnidirectional")
        #expect(changes.sectors[1].action == nil)
        #expect(changes.sectors[1].id == 5 && changes.sectors[1].azimuth == 120)
        #expect(changes.isCompleteSectorList, "part of a complete list")

        #expect(changes.cells.map(\.changeId) == [11, 12], "an action the app doesn't know is skipped")
        let nr = changes.cells[0]
        #expect(nr.rat == .nr)
        #expect(nr.mode == .sa)
        #expect(nr.cellType == .macro)
        #expect(nr.sectorKey == "s1")
        #expect(nr.values[.gnbid]?.value == 4_294_967_295)
        #expect(nr.values[.tac]?.value == 1000)
        #expect(nr.values[.arfcn]?.isCleared == true, "a null radio field is kept as null")
        #expect(nr.values[.earfcn] == nil)
        #expect(nr.flags[.supportsRedCap] == true)
        #expect(nr.notes == nil, "the cell will have no note")
        #expect(nr.extraPlmns == ["26002"])
        let deleted = changes.cells[1]
        #expect(deleted.action == .delete)
        #expect(deleted.rat == nil)
        #expect(deleted.extraPlmns == nil, "null keeps the stored networks")
        #expect(deleted.values.isEmpty)
    }

    @Test
    func aReopenedSubmissionStartsFromThePicksItHolds() throws {
        let photos = try #require(try decoded(Page<Submission>.self, Self.page).data.first?.changes.photos)
        #expect(photos.announcedCount == 2)
        #expect(photos.uploadedCount == 1)
        #expect(photos.picks.selectIds == ["p2"])
        #expect(photos.picks.removeIds == ["p1"])
        #expect(photos.picks.mainPhotoId == "p2")
    }

    @Test
    func aSubmissionWithUnknownActionAndStatusAndNoChangesStillDecodes() throws {
        let submission = try decoded(Submission.self, #"{"id":"x","action":"merge","status":"queued","createdAt":null}"#)
        #expect(submission.action == .other)
        #expect(submission.status == .other)
        #expect(submission.createdAt == .distantPast)
        #expect(submission.changes.cells.isEmpty && submission.changes.sectors.isEmpty)
        #expect(!submission.isPending)
    }

    @Test
    func aStationThisVersionCannotReadLeavesTheSubmissionWithoutIt() throws {
        let submission = try decoded(Submission.self, #"{"id":"x","action":"update","status":"pending","station":{"id":"broken"}}"#)
        #expect(submission.station == nil)
        #expect(submission.isPending)
        #expect(submission.comparesWithStation)
    }

    @Test
    func aSectorWithoutAKeyIsKeyedByItsId() throws {
        let sector = try decoded(Submission.SectorEntry.self, #"{"action":"update","id":9,"azimuth":40}"#)
        #expect(sector.key == "sector-9")
    }

    @Test
    func aCompleteSectorListPlansChangesAgainstTheLiveSectors() throws {
        let changes = try decoded(Submission.Changes.self, #"{"sectors":[{"id":5,"key":"a","azimuth":130},{"key":"b","azimuth":240}]}"#)
        let live = [Sector(id: 5, azimuth: 120), Sector(id: 6, azimuth: 300)]
        let plan = changes.sectorPlan(live: live)
        #expect(plan.sectors.map(\.kind) == [.changed, .added, .removed])
        #expect(plan.sectors.map(\.azimuth) == [130, 240, 300])
        #expect(changes.sectorPlan(live: nil).sectors.map(\.kind) == [.listed, .listed])
    }

    @Test
    func aCellFollowsItsProposedSectorBeforeTheStations() throws {
        let changes = try decoded(Submission.Changes.self, #"""
        {"sectors":[{"action":"create","key":"new","azimuth":10},{"action":"delete","id":7,"key":"old"}],
         "cells":[{"changeId":1,"action":"update","sectorKey":"new"},{"changeId":2,"action":"update","sectorId":7},
                  {"changeId":3,"action":"update","sectorId":8},{"changeId":4,"action":"update","isSectorCleared":true,"sectorKey":"new"}]}
        """#)
        let plan = changes.sectorPlan(live: [Sector(id: 7, azimuth: 90), Sector(id: 8, azimuth: 180)])
        let targets = changes.cells.map { plan.target(of: $0) }
        guard case let .proposed(added)? = targets[0] else { Issue.record("not the proposed sector"); return }
        #expect(added.key == "new")
        guard case .station(sectorID: 7)? = targets[1] else { Issue.record("a removed sector isn't a target"); return }
        guard case .station(sectorID: 8)? = targets[2] else { Issue.record("not the station's sector"); return }
        guard case .cleared? = targets[3] else { Issue.record("not cleared"); return }
    }
}

fileprivate extension ProposedValue {
    var isCleared: Bool {
        if case .cleared = self { return true }
        return false
    }
}
