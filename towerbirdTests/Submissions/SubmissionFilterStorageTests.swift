import Foundation
import Testing
@testable import towerbird

struct SubmissionFilterStorageTests {
    @Test func pickedFiltersAreSavedAndReadBack() throws {
        var filter = SubmissionFilter()
        filter.status = .accepted
        filter.operatorIDs = [5]
        filter.countryCodes = ["PL"]

        let restored = try #require(SubmissionFilter(rawValue: filter.rawValue))

        #expect(restored == filter)
        #expect(restored.activeCount == 3)
    }

    @Test func clearedFiltersSaveAsNone() throws {
        let restored = try #require(SubmissionFilter(rawValue: SubmissionFilter().rawValue))

        #expect(restored == SubmissionFilter())
        #expect(restored.activeCount == 0)
    }

    @Test func aStatusThatIsNotAFilterIsDropped() throws {
        let restored = try #require(SubmissionFilter(rawValue: #"{"status":"other","operatorIds":[5]}"#))

        #expect(restored.status == nil)
        #expect(restored.operatorIDs == [5])
    }

    @Test func eachServerKeepsItsOwnFilters() throws {
        let other = try Server.parse("btsearch.example").get()

        #expect(SubmissionFilter.storageKey(on: .official) != SubmissionFilter.storageKey(on: other))
    }
}
