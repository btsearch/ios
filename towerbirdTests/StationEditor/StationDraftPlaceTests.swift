import CoreLocation
import Testing
@testable import towerbird

@Suite @MainActor
struct StationDraftPlaceTests {
    private let catalog = EditFixtures.catalog()
    private let point = CLLocationCoordinate2D(latitude: 50.3, longitude: 19.1)

    private func draft(structure: EditJSON? = nil) -> StationDraft {
        var location = EditFixtures.location
        if let structure { location["structure"] = structure }
        return EditFixtures.draft(EditFixtures.station(location: location), catalog: catalog)
    }

    private func newStation() -> StationDraft {
        let subject = EditSubject(station: nil, operatorID: EditFixtures.orangeID, regionCountry: nil)
        return StationDraft(newStationWith: catalog.editConventions(for: subject), operatorID: EditFixtures.orangeID)
    }

    private func sentLocation(_ draft: StationDraft) -> String? {
        draft.changes().location.map { EditFixtures.encoded($0) }
    }

    @Test func coordinatesAreBothNeededAndInRange() {
        let draft = draft()
        #expect(draft.locationMessage == nil)

        draft.setLatitude("")
        #expect(draft.locationMessage == "Coordinates: enter both latitude and longitude.")
        #expect(draft.invalidCoordinates.latitude)
        #expect(!draft.invalidCoordinates.longitude)

        draft.setLatitude("90.1")
        #expect(draft.locationMessage == "Latitude: value from -90 to 90.")

        draft.setLatitude("50,3")
        draft.setLongitude("-180.1")
        #expect(draft.locationMessage == "Longitude: value from -180 to 180.")
        #expect(!draft.invalidCoordinates.latitude)
        #expect(draft.invalidCoordinates.longitude)
    }

    @Test func aNewStationIsAskedForCoordinatesOnlyOnceOneIsTyped() {
        let draft = newStation()
        #expect(draft.locationMessage == nil)
        #expect(!draft.invalidCoordinates.latitude)

        draft.setLongitude("19.1")
        #expect(draft.locationMessage == "Coordinates: enter both latitude and longitude.")
        #expect(draft.invalidCoordinates.latitude)
        #expect(!draft.invalidCoordinates.longitude)
    }

    @Test func aPointInAnotherCountryIsRefusedOnceItsRegionIsKnown() throws {
        let message = "The operator and the location are in different countries."
        let czech = try #require(catalog.region(40))

        let picked = draft()
        picked.setRegion(czech)
        #expect(picked.locationMessage == message)

        let moved = draft()
        moved.setPoint(point)
        moved.applyRegion(czech, at: point)
        #expect(moved.locationMessage == message)

        moved.setPoint(CLLocationCoordinate2D(latitude: 50.4, longitude: 19.1))
        #expect(moved.locationMessage == nil, "the region of the new point isn't known yet")
    }

    @Test func aMovedPointIsSentWithHowItMovesAndOnlyAPickedRegion() throws {
        let draft = draft()
        draft.setPoint(point)
        draft.applyRegion(try #require(catalog.region(13)), at: point)
        #expect(sentLocation(draft) == EditFixtures.normalized(#"{"latitude":50.3,"longitude":19.1,"move":"station"}"#))

        draft.setMove(.location)
        draft.setRegion(try #require(catalog.region(7)))
        #expect(sentLocation(draft) == EditFixtures.normalized(#"{"latitude":50.3,"longitude":19.1,"move":"location","regionId":7}"#))

        draft.returnToOwnLocation()
        draft.setRegion(try #require(catalog.region(12)))
        #expect(sentLocation(draft) == nil)
    }

    @Test func aStationMovingAloneTakesItsStructureAlong() {
        let draft = draft(structure: ["type": "latticeTower"])
        draft.setPoint(point)
        #expect(sentLocation(draft) == EditFixtures.normalized(#"{"latitude":50.3,"longitude":19.1,"move":"station","structure":{"type":"latticeTower","ownerId":null,"note":null}}"#))

        draft.setMove(.location)
        #expect(sentLocation(draft) == EditFixtures.normalized(#"{"latitude":50.3,"longitude":19.1,"move":"location"}"#))
    }

    @Test func aNewStationsPointIsNoMove() {
        let draft = newStation()
        draft.setPoint(point)
        #expect(sentLocation(draft) == EditFixtures.normalized(#"{"latitude":50.3,"longitude":19.1}"#))
    }
}
