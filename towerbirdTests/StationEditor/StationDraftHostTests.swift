import CoreLocation
import Testing
@testable import towerbird

@Suite @MainActor
struct StationDraftHostTests {
    private let tMobile = EditFixtures.station(id: 2, operator: EditFixtures.tMobile)

    private func draft(neighbours: LoadState<[Station]>?, host: Int? = 2) -> StationDraft {
        var poland = EditFixtures.poland
        poland["capabilities"] = ["official": true, "editableHostStations": true]
        let draft = EditFixtures.draft(EditFixtures.station(), catalog: EditFixtures.catalog(countries: [poland]))
        draft.setNeighbours(neighbours)
        draft.setHostStation(host)
        return draft
    }

    @Test func aHostIsAnotherOperatorsPhysicalStationAtTheSameLocation() {
        let sameOperator = EditFixtures.station(id: 2)
        let virtual = EditFixtures.station(id: 2, operator: EditFixtures.tMobile, hostStationID: 3)
        let guest = EditFixtures.station(id: 4, operator: EditFixtures.play, hostStationID: 1862)

        #expect(draft(neighbours: .loaded([tMobile])).hostMessage == nil)
        #expect(draft(neighbours: .loaded([])).hostMessage == "Host station: must be at the same location.")
        #expect(draft(neighbours: .loaded([sameOperator])).hostMessage == "Host station: must belong to another operator.")
        #expect(draft(neighbours: .loaded([virtual])).hostMessage == "Host station: the station you chose is virtual itself.")
        #expect(draft(neighbours: .loaded([tMobile, guest])).hostMessage == "Host station: other stations run on this station's hardware, so it can't be virtual.")
    }

    @Test func aHostIsRefusedUncheckedOnlyOnceItsNeighboursFailToLoad() {
        #expect(draft(neighbours: .loading).hostMessage == nil)
        #expect(draft(neighbours: .failed("offline")).hostMessage == "Host station: couldn't load the stations at this location to check it.")
        #expect(draft(neighbours: .failed("offline"), host: nil).hostMessage == nil)
    }

    @Test func onlyStationsThatCanHostAreOffered() {
        let neighbours = [
            EditFixtures.station(),
            tMobile,
            EditFixtures.station(id: 3),
            EditFixtures.station(id: 4, operator: EditFixtures.play, hostStationID: 2),
        ]
        #expect(draft(neighbours: .loaded(neighbours)).hostCandidates.map(\.id) == [2])

        let guest = EditFixtures.station(id: 5, operator: EditFixtures.play, hostStationID: 1862)
        #expect(draft(neighbours: .loaded(neighbours + [guest])).hostCandidates.isEmpty)
    }

    @Test func aStationMovingAloneLeavesItsHostBehind() {
        let draft = draft(neighbours: .loaded([tMobile]))
        #expect(draft.hostInPlace == 2)

        draft.setPoint(CLLocationCoordinate2D(latitude: 50.3, longitude: 19.1))
        #expect(draft.hostInPlace == nil)
        #expect(draft.hostCandidates.isEmpty)

        draft.setMove(.location)
        #expect(draft.hostInPlace == 2)
    }
}
