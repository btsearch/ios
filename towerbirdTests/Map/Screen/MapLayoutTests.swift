import SwiftUI
import Testing
@testable import towerbird

struct MapLayoutTests {
    private static let phone = MapLayout()
    private static let phoneSideways = MapLayout(isShort: true)
    private static let pad = MapLayout(window: .wide, isPad: true)
    private static let oldPad = MapLayout(window: .wide, isPad: true, hasLeadingSheets: false)
    private static let narrowPad = MapLayout(isPad: true)
    private static let openDuo = MapLayout(window: .wide, barsEdge: .trailing)
    private static let uprightDuo = MapLayout(window: .wide)
    private static let closedDuo = MapLayout(barsEdge: .trailing)
    private static let closedWideDuo = MapLayout(isShort: true, barsEdge: .leading)

    @Test(arguments: [
        (phone, MapLayout.Container.bottomSheet),
        (phoneSideways, .sidePanel),
        (pad, .leadingSheet),
        (oldPad, .sidePanel),
        (narrowPad, .bottomSheet),
        (openDuo, .leadingSheet),
        (uprightDuo, .leadingSheet),
        (closedDuo, .bottomSheet),
        (closedWideDuo, .sidePanel),
    ])
    func aStationOpensBesideTheMapWhereThereIsRoom(layout: MapLayout, container: MapLayout.Container) {
        #expect(layout.container == container)
        #expect((layout.arrangement(in: MapSpace()).sidePanel == nil) == (container == .bottomSheet))
    }

    @Test func onlyThePhoneCountsAtTheTop() {
        #expect([Self.phone, Self.phoneSideways].allSatisfy { $0.countEdge == .top })
        #expect([Self.pad, Self.oldPad, Self.narrowPad, Self.openDuo, Self.uprightDuo, Self.closedDuo, Self.closedWideDuo].allSatisfy { $0.countEdge == .bottom })
    }

    @Test func tabsHideOnlyWhereTheStationWouldCoverThem() {
        #expect(Self.uprightDuo.hidesTabs(whenOpen: true, isExpanded: false))
        #expect(!Self.uprightDuo.hidesTabs(whenOpen: false, isExpanded: true))
        #expect(!Self.phoneSideways.hidesTabs(whenOpen: true, isExpanded: false))
        #expect(Self.phoneSideways.hidesTabs(whenOpen: true, isExpanded: true))
        #expect([Self.phone, Self.pad, Self.oldPad, Self.narrowPad, Self.openDuo, Self.closedDuo].allSatisfy { !$0.hidesTabs(whenOpen: true, isExpanded: true) })
    }

    @Test(arguments: [
        (pad, CGSize(width: 1210, height: 834), EdgeInsets(top: 32, leading: 0, bottom: 20, trailing: 0), 777),
        (oldPad, CGSize(width: 834, height: 1210), EdgeInsets(top: 32, leading: 0, bottom: 20, trailing: 0), 589),
        (openDuo, CGSize(width: 951, height: 669), EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84), 627.5),
        (uprightDuo, CGSize(width: 669, height: 951), EdgeInsets(top: 82, leading: 0, bottom: 34, trailing: 0), 498.5),
        (phoneSideways, CGSize(width: 874, height: 402), EdgeInsets(top: 0, leading: 62, bottom: 20, trailing: 62), 597.5),
        (closedWideDuo, CGSize(width: 678, height: 466), EdgeInsets(top: 0, leading: 84, bottom: 34, trailing: 0), 545),
    ])
    func aStationLandsInTheMiddleOfTheMapBesideThePanel(layout: MapLayout, size: CGSize, safeArea: EdgeInsets, x: CGFloat) throws {
        let room = MapRoom(
            size: size,
            safeArea: UIEdgeInsets(top: safeArea.top, left: safeArea.leading, bottom: safeArea.bottom, right: safeArea.trailing),
            windowBottom: 0
        )
        let space = MapSpace(size: size, safeArea: safeArea)
        let panel = try #require(layout.arrangement(in: space).sidePanel)

        #expect(try #require(room.center(under: .side(panel))).x == x)
        #expect(room.crosshair(beside: panel).x == x)
        #expect(room.size.width / 2 + room.landingOffset(under: .side(panel)).dx == x)
        #expect(layout.panelRoom(in: space).leading + MapPanelRoom.width == safeArea.leading + panel.left)
    }

    @Test(arguments: [
        (HorizontalEdge?.some(.leading), 62, 16, 874 - 60),
        (.trailing, 62, 62, 874 - 106),
        (nil, 62, 78, 874 - 122),
        (.leading, 0, 16, 874 - 60),
    ] as [(HorizontalEdge?, CGFloat, CGFloat, CGFloat)])
    func thePhonesButtonsGoToTheEdgeWithoutTheIsland(island: HorizontalEdge?, inset: CGFloat, fromEdge: CGFloat, freeUpTo: CGFloat) throws {
        let layout = MapLayout(isShort: true, islandEdge: island)
        let size = CGSize(width: 874, height: 402)
        let space = MapSpace(size: size, safeArea: EdgeInsets(top: 0, leading: inset, bottom: 64, trailing: inset))
        let room = MapRoom(size: size, safeArea: UIEdgeInsets(top: 0, left: inset, bottom: 64, right: inset), windowBottom: 20)
        let arrangement = layout.arrangement(in: space)
        let panel = try #require(arrangement.sidePanel)

        #expect(inset + 16 - layout.controlsOffset(in: space).width == fromEdge)
        #expect(room.area(under: .side(panel)).maxX == freeUpTo)
        #expect(room.listPadding(under: .uncovered, around: arrangement.furniture).right >= size.width - freeUpTo + 16)
        #expect(room.listPadding(under: .side(panel), around: arrangement.furniture).right == size.width - freeUpTo + 16)
        #expect(room.edges(under: .side(panel)).left == inset + 381)
    }

    @Test func onlyAPhoneOnItsSideMovesItsButtons() {
        let space = MapSpace(size: CGSize(width: 678, height: 466), safeArea: EdgeInsets(top: 0, leading: 84, bottom: 34, trailing: 62))
        let others = [Self.phone, Self.pad, Self.oldPad, Self.narrowPad, Self.openDuo, Self.uprightDuo, Self.closedDuo, Self.closedWideDuo]

        for var layout in others {
            layout.islandEdge = .leading
            #expect(layout.controlsOffset(in: space) == .zero)
        }
    }

    @Test func aBookKeepsTheStationAndTheCrosshairOffTheFold() throws {
        let fold = CGRect(x: 456, y: 0, width: 40, height: 669)
        let space = MapSpace(size: CGSize(width: 951, height: 669), safeArea: EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84))
        let room = MapRoom(size: space.size, safeArea: UIEdgeInsets(top: 0, left: 0, bottom: 34, right: 84), windowBottom: 34)
        let layout = MapLayout(window: .wide, barsEdge: .trailing, fold: fold)
        let arrangement = layout.arrangement(in: space)
        let sides = try #require(arrangement.sidePanel)

        #expect(layout.panelRoom(in: space).leading + MapPanelRoom.width < fold.minX)
        #expect(try #require(room.center(under: .side(sides))).x == 681.5)
        #expect(sides.left == fold.maxX)
        #expect(arrangement.foldedSides == sides)
        #expect(Self.openDuo.arrangement(in: space).foldedSides == nil)
    }

    @Test func aLaptopKeepsTheMapAboveTheFoldAndThePanelBelowIt() throws {
        let fold = CGRect(x: 0, y: 456, width: 669, height: 40)
        let space = MapSpace(size: CGSize(width: 669, height: 951), safeArea: EdgeInsets(top: 82, leading: 0, bottom: 34, trailing: 0))
        let room = MapRoom(size: space.size, safeArea: UIEdgeInsets(top: 82, left: 0, bottom: 34, right: 0), windowBottom: 34)
        let layout = MapLayout(window: .wide, fold: fold)
        let arrangement = layout.arrangement(in: space)
        let sides = try #require(arrangement.sidePanel)
        let panel = layout.panelRoom(in: space)
        let center = try #require(room.center(under: .side(sides)))

        #expect(center.x == 304.5)
        #expect(center.y > 82 && center.y < fold.minY)
        #expect(room.crosshair(beside: sides).y < fold.minY)
        #expect(room.area(under: .side(sides)).maxY == fold.minY)
        #expect(room.coveragePadding(under: .side(sides), around: arrangement.furniture).bottom > 951 - fold.minY)
        #expect(panel.page.top >= fold.maxY)
        #expect(panel.page.top + panel.pageHeight < 951)
        #expect(panel.tallestCard < panel.pageHeight)
    }

    @Test func aFoldCountsOnlyOnTheOpenDuo() {
        let layout = MapLayout(barsEdge: .trailing, fold: CGRect(x: 0, y: 300, width: 466, height: 40))
        #expect(layout.arrangement(in: MapSpace(size: CGSize(width: 466, height: 678))).foldedSides == nil)
    }

    @Test func onATallClosedDuoTheButtonsAreLevelWithTheCameraAndTheMapStartsUnderThem() throws {
        var layout = Self.closedDuo
        layout.camera = CGRect(x: 400, y: 29, width: 37, height: 37)
        let space = MapSpace(size: CGSize(width: 466, height: 678), safeArea: EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84))
        let room = MapRoom(size: space.size, safeArea: UIEdgeInsets(top: 0, left: 0, bottom: 34, right: 84), windowBottom: 34)
        let furniture = layout.arrangement(in: space).furniture
        let rowBottom = layout.topMargin + 44
        let center = try #require(room.center(under: .uncovered, around: furniture))

        #expect(layout.topMargin + 22 == 47.5)
        #expect(center.y > (rowBottom + 644) / 2 - 10)
        #expect(room.listPadding(under: .uncovered, around: furniture).top > rowBottom)
        #expect([Self.openDuo, Self.closedWideDuo, Self.pad, Self.phone].allSatisfy { $0.arrangement(in: space).furniture.topRoom == 0 })
    }

    @Test func aPhoneCardStaysOverTheTabsAndItsPageDoesNot() {
        let room = Self.phoneSideways.panelRoom(in: MapSpace(size: CGSize(width: 874, height: 402), safeArea: EdgeInsets(top: 0, leading: 62, bottom: 64, trailing: 62)))

        #expect(room.cardHeight(fitting: 500) == 314)
        #expect(room.cardHeight(fitting: 280) == 280)
        #expect(room.cardBottom >= 64)
        #expect(room.pageHeight == 386)
    }
}
