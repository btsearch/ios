import Foundation
import Testing
@testable import towerbird

struct NotificationReadBoundTests {
    @Test
    func markingAllReadStopsJustAfterTheNewestLoadedNotification() throws {
        let items = try decoded([AppNotification].self, #"""
            [{"id":"a","type":"stationPhotosAdded","isRead":false,"createdAt":"2026-03-01T10:00:00.123Z","updatedAt":"2026-03-02T10:00:00.456Z"},
             {"id":"b","type":"submissionAccepted","isRead":true,"createdAt":"2026-03-03T08:00:00.789Z"}]
            """#)
        let bound = try #require(AppNotification.readBound(of: items))
        let newest = try #require(APIDate.parse("2026-03-03T08:00:00.789Z"))
        let later = try #require(APIDate.parse("2026-03-03T08:00:00.791Z"))

        #expect(bound > newest)
        #expect(bound < later)
        #expect(APIDate.string(bound) >= "2026-03-03T08:00:00.789Z")
        #expect(AppNotification.readBound(of: []) == nil)
    }
}
