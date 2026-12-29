import Testing
import UIKit
@testable import towerbird

struct MapRoomTests {
    private static let panel = UIEdgeInsets(top: 0, left: 380, bottom: 0, right: 60)

    private static func room(_ width: CGFloat, _ height: CGFloat, top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0, windowBottom: CGFloat = 0) -> MapRoom {
        MapRoom(size: CGSize(width: width, height: height), safeArea: UIEdgeInsets(top: top, left: left, bottom: bottom, right: right), windowBottom: windowBottom)
    }

    private static let iPhone = room(402, 874, top: 62, bottom: 83, windowBottom: 34)

    @Test func aStationLandsBetweenTheTopBarAndTheSheet() {
        #expect(Self.iPhone.center(under: .sheet(contentHeight: 300)) == CGPoint(x: 201, y: (74 + 512) / 2))
    }

    @Test func aSheetNeverCountsForMoreThanHalfTheMap() {
        let tall = Self.iPhone.center(under: .sheet(contentHeight: 700))

        #expect(tall == Self.iPhone.center(under: .sheet(contentHeight: nil)))
        #expect(Self.iPhone.edges(under: .sheet(contentHeight: 700)).bottom == 471)
        #expect(Self.iPhone.sheetHeight(fitting: 700) == nil)
    }

    @Test func aFitLeavesOutThePanelAndTheControls() {
        let room = Self.room(1210, 834, top: 32, bottom: 20)
        let sides = UIEdgeInsets(top: 0, left: 404, bottom: 0, right: 60)

        #expect(room.listPadding(under: .side(sides), around: MapFurniture(countEdge: .bottom)).left == 444)
        #expect(room.coveragePadding(under: .side(sides), around: MapFurniture(countEdge: .bottom)).right == 76)
        #expect(room.coveragePadding(under: .uncovered, around: MapFurniture(countEdge: .bottom)).left == 40)
    }

    @Test func aFitLeavesOutTheCountWhereverItIs() {
        let labelHeight: CGFloat = 44
        let atTop = Self.iPhone.listPadding(under: .uncovered, around: MapFurniture(countEdge: .top))
        let atBottom = Self.iPhone.listPadding(under: .uncovered, around: MapFurniture(countEdge: .bottom))

        #expect(atTop.top - atBottom.top >= labelHeight)
        #expect(atTop.bottom < atBottom.bottom)
        #expect(atBottom.bottom >= Self.iPhone.safeArea.bottom + labelHeight)
        #expect(Self.iPhone.coveragePadding(under: .sheet(contentHeight: 300), around: MapFurniture(countEdge: .top)) == Self.iPhone.coveragePadding(under: .sheet(contentHeight: 300), around: MapFurniture(countEdge: .bottom)))
    }

    @Test func theTrailsCheckLooksOnlyWhereTheMapShows() {
        #expect(Self.iPhone.area(under: .side(.zero)) == CGRect(x: 0, y: 62, width: 402, height: 729))
        #expect(Self.room(1000, 700, top: 32, bottom: 20).area(under: .side(Self.panel)) == CGRect(x: 380, y: 54, width: 560, height: 626))
        #expect(Self.room(400, 700).area(under: .side(Self.panel)) == CGRect(x: 0, y: 0, width: 400, height: 700))
    }
}
