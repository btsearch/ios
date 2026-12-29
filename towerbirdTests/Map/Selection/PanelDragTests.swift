import Testing
import UIKit
@testable import towerbird

@MainActor
struct PanelDragTests {
    @Test func aDragBelongsToThePanelOnlyWhereEveryListIsAtItsTop() {
        let touched = UIView()
        let inner = UIScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let outer = UIScrollView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        inner.addSubview(touched)
        outer.addSubview(inner)
        outer.contentInset.top = 50
        outer.contentOffset.y = -50
        #expect(PanelDrag.Coordinator.isScrolledToTop(touched))

        inner.contentOffset = CGPoint(x: 40, y: 0)
        #expect(PanelDrag.Coordinator.isScrolledToTop(touched), "a row scrolled sideways is still at its top")
        outer.contentOffset.y = 0
        #expect(!PanelDrag.Coordinator.isScrolledToTop(touched))
    }

    @Test func aFullPageMovesOnlyDownAndACardBothWays() {
        let drag = PanelDrag.Coordinator()
        #expect(drag.begins(with: CGPoint(x: 10, y: 200)))
        #expect(!drag.begins(with: CGPoint(x: 10, y: -200)))
        drag.grows = true
        #expect(drag.begins(with: CGPoint(x: 10, y: -200)))
        #expect(!drag.begins(with: CGPoint(x: 200, y: 100)))
    }
}
