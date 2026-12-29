import Testing
@testable import towerbird

struct FocusHandoverTests {
    private func opened(_ location: String) -> FocusHandover<String> {
        var handover = FocusHandover<String>()
        handover.show([location], of: location)
        handover.finish()
        return handover
    }

    @Test
    func shapesStayWhileTheNextLocationIsStillLoading() {
        var handover = opened("a")
        handover.show([], of: nil)
        handover.show(["b"], of: "b")
        #expect(handover.leaving == ["a"])
    }

    @Test
    func everyLocationPassedInAQuickSwitchKeepsItsShapes() {
        var handover = opened("a")
        handover.show(["b"], of: "b")
        handover.show(["c"], of: "c")
        #expect(handover.leaving == ["a", "b"])
    }

    @Test
    func aRedrawOfTheSameLocationKeepsTheLeavingShapes() {
        var handover = opened("a")
        handover.show(["b"], of: "b")
        handover.show(["b, longer"], of: "b")
        #expect(handover.leaving == ["a"])
        #expect(handover.isPending)
    }

    @Test
    func aFinishedSwitchLeavesNothingBehind() {
        var handover = opened("a")
        handover.show(["b"], of: "b")
        handover.finish()
        #expect(handover.leaving.isEmpty)
        #expect(!handover.isPending)
    }

    @Test
    func aRedrawAfterTheSwitchReplacesTheShapesAtOnce() {
        var handover = opened("a")
        handover.show(["a, longer"], of: "a")
        #expect(handover.leaving.isEmpty)
        #expect(!handover.isPending)
    }

    @Test
    func comingBackToALocationDoesNotDrawItTwice() {
        var handover = opened("a")
        handover.show(["b"], of: "b")
        handover.show(["a"], of: "a")
        #expect(handover.leaving == ["b"])
    }
}
