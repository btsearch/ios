import Testing
@testable import towerbird

struct GroupedInOrderTests {
    @Test func groupsKeepTheOrderTheirKeysFirstAppearIn() {
        let groups = ["b1", "a1", "b2", "c1", "a2"].groupedInOrder { $0.prefix(1) }

        #expect(groups.map { $0.key } == ["b", "a", "c"])
        #expect(groups.map { $0.elements } == [["b1", "b2"], ["a1", "a2"], ["c1"]])
    }
}
