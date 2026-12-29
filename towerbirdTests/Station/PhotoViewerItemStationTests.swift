import Foundation
import Testing
@testable import towerbird

struct PhotoViewerItemStationTests {
    private func photo(_ id: String, shownOn selections: [(station: Int, isMain: Bool)]) throws -> Photo {
        try StationTestFixtures.decode([
            "id": id,
            "locationId": 501,
            "urls": ["thumb": "thumb-\(id)", "display": "display-\(id)"],
            "selections": selections.map { ["stationId": $0.station, "isMain": $0.isMain] },
        ])
    }

    private func item(_ photo: Photo) -> PhotoViewer.Item {
        PhotoViewer.Item(photo: photo, context: .station(1862), operatorName: { _ in "" })
    }

    @Test func aPhotoMainOnlyForAnotherStationIsNotThisStationsMain() throws {
        let shared = try photo("shared", shownOn: [(1862, false), (2001, true)])
        let plain = try photo("a", shownOn: [(1862, false)])

        #expect(!item(shared).isMain)
        #expect(!item(plain).isMain)
    }

    @Test func thisStationsMainPhotoIsMain() throws {
        let main = try photo("main", shownOn: [(2001, false), (1862, true)])

        #expect(item(main).isMain)
    }
}
