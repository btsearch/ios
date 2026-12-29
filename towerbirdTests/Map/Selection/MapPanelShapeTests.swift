import CoreGraphics
import Testing
@testable import towerbird

struct MapPanelShapeTests {
    @Test(arguments: [
        (149, .closed),
        (151, .resting),
        (499, .resting),
        (501, .full),
    ] as [(CGFloat, MapPanelShape.Stop)])
    func aDraggedPanelStopsAtTheNearerHeightAndClosesBelowHalfItsCard(height: CGFloat, stop: MapPanelShape.Stop) {
        #expect(MapPanelShape(resting: 300, full: 700).stop(at: height) == stop)
    }

    @Test func aPanelWithoutAFullHeightOnlyCloses() {
        let shape = MapPanelShape(resting: 300)

        #expect(shape.stop(at: 100) == .closed)
        #expect(shape.stop(at: 900) == nil)
    }
}
