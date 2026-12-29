import Foundation
import Testing
@testable import towerbird

struct UserListTests {
    @Test func stationCountIncludesRegisterSites() throws {
        let list = try decoded(UserList.self, #"""
            {"id":"a","name":"Watched","isPublic":false,"isOwner":true,"notificationsEnabled":false,"itemCounts":{"stations":3,"officialSites":2}}
            """#)

        #expect(list.stationCount == 5)
    }
}
