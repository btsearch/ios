import Foundation
import Testing
@testable import towerbird

struct HistoryDayTests {
    private func item(_ id: Int, isRevert: Bool = false, kinds: [String], at createdAt: String = "2026-11-09T10:00:00Z") throws -> HistoryItem {
        try StationTestFixtures.decode([
            "id": id,
            "createdAt": createdAt,
            "isRevert": isRevert,
            "changes": kinds.map { ["kind": $0, "action": "update"] },
        ])
    }

    @Test func aRevertShowsUnderEveryCategoryItTouched() throws {
        let revert = try item(1, isRevert: true, kinds: ["location", "cells"])

        #expect(HistoryDay.group([revert], filter: .cells).flatMap(\.entries).map(\.id) == ["1"])
        #expect(HistoryDay.group([revert], filter: .location).flatMap(\.entries).map(\.id) == ["1"])
        #expect(HistoryDay.group([revert], filter: .photos).isEmpty)
    }

    @Test func anEditSplitsIntoOneEntryPerChange() throws {
        let edit = try item(2, kinds: ["station", "cells"])

        #expect(HistoryDay.group([edit], filter: nil).flatMap(\.entries).map(\.id) == ["2-0", "2-1"])
        #expect(HistoryDay.group([edit], filter: .cells).flatMap(\.entries).map(\.id) == ["2-1"])
        #expect(HistoryCategory.present(in: [edit]) == [.cells, .details])
    }
}
