import CoreGraphics
import Testing
@testable import towerbird

@MainActor
struct StationScrollTests {
    @Test func aPageComesBackWhereItWasWithOrWithoutTheMapAboveIt() {
        let scroll = StationScroll()
        scroll.keep(500, headerTop: 144)
        #expect(scroll.offset(headerTop: 144) == 500)
        #expect(scroll.offset(headerTop: 16) == 372)

        scroll.keep(100, headerTop: 144)
        #expect(scroll.offset(headerTop: 144) == 100)
        #expect(scroll.offset(headerTop: 16) == 0, "the header wasn't scrolled yet")
    }

    @Test func startingOverAndSwitchingTheSourceBeginAtTheTop() {
        let page = StationPage(target: .database(1862))
        let station = page.database(1862, cached: nil)
        let site = page.register(42, cached: nil)

        station.scroll.keep(500, headerTop: 16)
        #expect(page.database(1862, cached: nil).scroll.offset == 500)
        page.startOver()
        #expect(station.scroll.offset == 0)

        site.scroll.keep(300, headerTop: 16)
        page.show(.register(42))
        #expect(page.register(42, cached: nil).scroll.offset == 0)

        station.scroll.keep(500, headerTop: 16)
        page.show(.database(1862))
        #expect(station.scroll.offset == 0)
    }
}
