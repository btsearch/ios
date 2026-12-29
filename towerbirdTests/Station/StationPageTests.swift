import Testing
@testable import towerbird

@MainActor
struct StationPageTests {
    @Test func changingTheOperatorKeepsThePageAndStartingOverReturnsToTheFirst() {
        let page = StationPage(target: .estimated(3))
        let first = page.estimated(3, cached: nil)
        first.tab = .directions
        page.show(.estimated(5))
        #expect(page.shown == .estimated(5))
        #expect(page.counterpart == nil)
        #expect(page.estimated(3, cached: nil) === first)

        page.startOver()
        #expect(page.shown == .estimated(3))
        #expect(first.tab == .details)
    }
}
