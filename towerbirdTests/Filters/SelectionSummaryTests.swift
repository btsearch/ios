import Testing
@testable import towerbird

struct SelectionSummaryTests {
    @Test(arguments: [
        ([], nil, "none"),
        (["A", "B"], nil, "A, B"),
        (["A", "B", "C", "D"], nil, "A, B +2"),
        (["A", "B", "C"], 3, "none"),
    ] as [([String], Int?, String)])
    func aSummaryNamesTwoItemsAndCountsTheRest(items: [String], total: Int?, expected: String) {
        #expect(SelectionSummary.text(items, of: total, none: "none") == expected)
    }
}
