import SwiftUI
import Testing
@testable import towerbird

@MainActor
struct WindowLayoutTests {
    private nonisolated static let openDuo = CGSize(width: 951, height: 669)
    private nonisolated static let uprightDuo = CGSize(width: 669, height: 951)
    private nonisolated static let closedDuo = CGSize(width: 466, height: 678)
    private nonisolated static let closedWideDuo = CGSize(width: 678, height: 466)

    private static func keeper(_ size: CGSize, isRegular: Bool, settleDelay: Duration = .seconds(60)) -> WindowLayoutKeeper {
        let keeper = WindowLayoutKeeper(settleDelay: settleDelay)
        keeper.classesDidChange(isRegular: isRegular)
        keeper.sizeDidChange(to: size)
        return keeper
    }

    @Test(arguments: [
        (openDuo, true, WindowLayout.wide),
        (uprightDuo, true, .wide),
        (CGSize(width: 834, height: 1210), true, .wide),
        (closedDuo, false, .narrow),
        (closedWideDuo, false, .narrow),
        (CGSize(width: 402, height: 874), false, .narrow),
        (CGSize(width: 874, height: 402), false, .narrow),
        (CGSize(width: 956, height: 440), false, .narrow),
    ])
    func aSettledWindowIsKnownAtOnce(size: CGSize, isRegular: Bool, layout: WindowLayout) {
        #expect(Self.keeper(size, isRegular: isRegular).layout == layout)
    }

    @Test(arguments: [openDuo, uprightDuo], [closedDuo, closedWideDuo])
    func aFoldSwitchesOnceClassAndSizeAgree(open: CGSize, closed: CGSize) {
        let keeper = Self.keeper(open, isRegular: true)

        keeper.classesDidChange(isRegular: false)
        #expect(keeper.layout == .wide)
        keeper.sizeDidChange(to: closed)
        #expect(keeper.layout == .narrow)

        keeper.classesDidChange(isRegular: true)
        #expect(keeper.layout == .narrow)
        keeper.sizeDidChange(to: open)
        #expect(keeper.layout == .wide)

        keeper.sizeDidChange(to: closed)
        #expect(keeper.layout == .wide)
        keeper.classesDidChange(isRegular: false)
        #expect(keeper.layout == .narrow)
    }

    @Test(arguments: [
        ("open, wide", 0, 84, HorizontalEdge?.some(.trailing)),
        ("open, upright", 0, 0, nil),
        ("closed, tall", 0, 84, .trailing),
        ("closed, wide", 84, 0, .leading),
        ("phone, sideways", 62, 62, nil),
    ] as [(String, CGFloat, CGFloat, HorizontalEdge?)])
    func theBarsAreWhereTheSafeAreaIsWider(position: String, leading: CGFloat, trailing: CGFloat, edge: HorizontalEdge?) {
        let keeper = WindowLayoutKeeper()
        keeper.safeAreaDidChange(leading: 0, trailing: 84)
        keeper.safeAreaDidChange(leading: leading, trailing: trailing)
        #expect(keeper.barsEdge == edge)
    }

    @Test func aWindowThatStaysBetweenFollowsItsClasses() async throws {
        let keeper = Self.keeper(Self.openDuo, isRegular: true, settleDelay: .milliseconds(20))

        keeper.classesDidChange(isRegular: false)
        keeper.sizeDidChange(to: CGSize(width: 660, height: 900))
        #expect(keeper.layout == .wide)
        try await waitUntil { keeper.layout == .narrow }
    }
}
