import CoreGraphics
import Testing
@testable import towerbird

@MainActor
struct PageColumnsTests {
    @Test(arguments: [(640, 0), (669, 0), (691, 0), (756, 0), (834, 0), (951, 84), (1158, 0), (1210, 0)] as [(CGFloat, CGFloat)])
    func thePageKeepsEnoughRoomForBothColumnsToShow(width: CGFloat, bars: CGFloat) {
        let keeper = WindowLayoutKeeper()
        keeper.sizeDidChange(to: CGSize(width: width, height: 800))
        let columns = keeper.columns

        #expect(columns.list >= 240)
        #expect(width - bars - columns.list >= PageColumns.narrowestPage)
    }

    @Test func aBookPutsTheColumnsOnBothSidesOfTheFold() {
        let keeper = WindowLayoutKeeper()
        keeper.sizeDidChange(to: CGSize(width: 951, height: 669))
        let flat = keeper.columns

        keeper.foldDidChange(to: CGRect(x: 456, y: 0, width: 40, height: 669))
        #expect(keeper.columns.list == 456)
        #expect(keeper.columns.list + keeper.columns.fold == 496)

        keeper.foldDidChange(to: nil)
        #expect(keeper.columns == flat)
    }

    @Test func aLaptopLeavesTheColumnsAlone() {
        let keeper = WindowLayoutKeeper()
        keeper.sizeDidChange(to: CGSize(width: 669, height: 951))
        let flat = keeper.columns

        keeper.foldDidChange(to: CGRect(x: 0, y: 456, width: 669, height: 40))
        #expect(keeper.columns == flat)
    }
}
