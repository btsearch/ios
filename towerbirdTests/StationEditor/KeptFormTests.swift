import CoreLocation
import Foundation
import Testing
@testable import towerbird

@Suite @MainActor
struct KeptFormTests {
    private let catalog = EditFixtures.catalog()

    private func station(notes: String = "Roof") -> Station {
        EditFixtures.station(
            cells: [EditFixtures.cell(1, .lte, ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 1, "pci": 10])],
            sectors: [(11, 0)],
            extra: ["notes": notes]
        )
    }

    @Test func aKeptFormSurvivesTheDiskAndLaysOnlyTheUsersEditsOverTheStationAsItIsNow() throws {
        let opened = EditFixtures.draft(station(), catalog: catalog)
        opened.setSiteID("1001B")
        opened.setAzimuth("90", forSectorID: Sector.storedKey(11))
        let kept = KeptForm(base: opened.opened, edited: opened.snapshot, sent: nil, sendKeys: [:], origin: nil)
        let read = try #require(KeptForm.decode(try JSONEncoder().encode(kept)))
        #expect(read == kept)

        let later = EditFixtures.draft(station(notes: "Roof, east side"), catalog: catalog)
        later.restore(read.edited, over: read.base, catalog: catalog)

        #expect(later.siteID == "1001B")
        #expect(later.notes == "Roof, east side")
        #expect(later.sectors.map(\.azimuth) == ["90"])
        #expect(later.isTouched)
    }

    @Test func restoringKeepsEveryFieldTheUserChanged() throws {
        let catalog = EditFixtures.catalog(bands: EditFixtures.bands + [EditFixtures.band(6, "nr", code: "n1", number: 1, name: "NR 2100", mhz: 2100, duplex: "fdd")])
        var location = EditFixtures.location
        location["structure"] = ["type": "latticeTower", "owner": ["id": 9, "countryCode": "PL", "name": "Example Towers"], "note": "Mast"] as EditJSON
        let station = EditFixtures.station(
            cells: [
                EditFixtures.cell(1, .lte, ["bandId": 1, "sectorId": 11, "tac": 53303, "enbid": 100, "clid": 1, "pci": 10]),
                EditFixtures.cell(3, .lte, ["bandId": 1, "sectorId": 12, "tac": 53303, "enbid": 100, "clid": 2, "pci": 11]),
                EditFixtures.cell(2, .nr, ["bandId": 3, "sectorId": 11, "mode": "sa", "tac": 53303, "gnbid": 1, "gnbidLength": 24, "clid": 1, "pci": 7]),
            ],
            sectors: [(11, 0), (12, 120), (13, 240)],
            location: location,
            extra: ["notes": "Roof", "backhaul": ["medium": "microwave", "speedMbps": 100, "model": "MW 80"] as EditJSON]
        )
        let draft = EditFixtures.draft(station, catalog: catalog)
        let base = draft.snapshot
        let joined = EditFixtures.decode(Location.self, ["id": 777, "countryCode": "PL", "regionId": 13, "city": "Gliwice", "address": "ul. Zwycięstwa 1", "latitude": 50.29, "longitude": 18.67] as EditJSON)
        let tMobile = catalog.editConventions(for: EditSubject(station: station, operatorID: EditFixtures.tMobileID, regionCountry: nil))

        draft.setOperator(EditFixtures.tMobileID, conventions: tMobile, clearsOwner: false)
        draft.setAction(.delete)
        draft.setHostStation(99)
        draft.setSiteID("1001B")
        draft.setIdentifier("10001", for: .networksId)
        draft.setNotes("Mast")
        draft.setMove(.location)
        draft.joinLocation(joined, stationCount: 3)
        draft.setRegion(try #require(catalog.region(7)))
        draft.setCity("Bytom")
        draft.setAddress("ul. Dworcowa 2")
        draft.setStructureType(StructureType(rawValue: "monopole"))
        draft.proposeOwner("New Towers")
        draft.setStructureNote("East side")
        draft.setBackhaulMedium(.fiber)
        draft.setBackhaulSpeed("200")
        draft.setAzimuth("90", forSectorID: Sector.storedKey(11))
        draft.removeSector(try #require(draft.sectors.first { $0.sectorID == 13 }))
        draft.removeCell(try #require(draft.cells.first { $0.cellID == 1 }))
        var nr = try #require(draft.cells.first { $0.cellID == 2 })
        nr.mode = .nsa
        nr.bandID = 6
        nr.cellType = .micro
        nr.sectorRef = .existing(id: 12)
        nr.values[.pci] = "8"
        nr.isFlagOn = true
        nr.notes = "Roof"
        nr.extraPlmns = ["26006"]
        draft.saveCell(nr)
        draft.setSharedAreaCode("53304", for: .lte)
        draft.setReviewerNote("Seen from the street")
        let edited = draft.snapshot
        let storedNR = try #require(base.form.cells.first { $0.cellID == 2 })

        #expect(Self.unchanged(edited.form, base.form) == [])
        #expect(Self.unchanged(edited.form.place, base.form.place) == [])
        #expect(Self.unchanged(edited.form.place.structure, base.form.place.structure) == [])
        #expect(Self.unchanged(edited.form.backhaul, base.form.backhaul) == [])
        #expect(Self.unchanged(try #require(edited.form.cells.first { $0.cellID == 2 }), storedNR, ignoring: ["id", "cellID", "rat"]) == [])

        let later = EditFixtures.draft(station, catalog: catalog)
        later.restore(edited, over: base, catalog: catalog)

        #expect(later.snapshot.form == edited.form)
    }

    private static func unchanged(_ edited: Any, _ base: Any, ignoring: Set<String> = []) -> [String] {
        let baseFields = Dictionary(Mirror(reflecting: base).children.compactMap { child in child.label.map { ($0, child.value) } }) { first, _ in first }
        return Mirror(reflecting: edited).children.compactMap { child in
            guard let label = child.label, !ignoring.contains(label), let old = baseFields[label] else { return nil }
            guard let value = child.value as? any Equatable else { return label }
            return value.isEqual(to: old) ? label : nil
        }
    }

    @Test(arguments: [
        (APIError.transport("offline"), FormKeeper.SentState.waiting),
        (.http(status: 404, code: "NOT_FOUND", message: .init(text: nil, host: "h")), .unsent),
        (.http(status: 500, code: nil, message: .init(text: nil, host: "h")), .unknown),
        (.unauthorized(host: "h"), .unknown),
        (.decoding("bad"), .unknown),
    ] as [(APIError, FormKeeper.SentState)])
    func onlyNotFoundCountsASentFormAsUnsent(_ error: APIError, _ state: FormKeeper.SentState) {
        #expect(FormKeeper.SentState.after(error) == state)
    }

    @Test func aFormAnOlderVersionKeptIsDropped() {
        #expect(KeptForm.decode(Data(#"{"version":1}"#.utf8)) == nil)
    }

    @Test func startingOverLeavesNothingToKeep() {
        let draft = EditFixtures.draft(station(), catalog: catalog)
        draft.setSiteID("1001B")
        draft.setAction(.delete)
        #expect(draft.isTouched)

        draft.restore(draft.opened, over: draft.snapshot, catalog: catalog)

        #expect(!draft.isTouched)
        #expect(draft.action == .update)
    }

    @Test func aRegionLookedUpForTheNewPointIsNotTheUsersEdit() throws {
        let conventions = catalog.editConventions(for: EditSubject(station: nil, operatorID: EditFixtures.orangeID, regionCountry: nil))
        let draft = StationDraft(newStationWith: conventions, operatorID: EditFixtures.orangeID)
        let point = CLLocationCoordinate2D(latitude: 50.24, longitude: 19.02)
        draft.setPoint(point)
        draft.markOpened()

        draft.applyRegion(try #require(catalog.region(12)), at: point)

        #expect(draft.place.region.id == 12)
        #expect(draft.isRegionFromPoint)
        #expect(!draft.isTouched)
    }
}

private extension Equatable {
    func isEqual(to other: Any) -> Bool {
        self == other as? Self
    }
}
