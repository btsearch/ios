import CoreLocation
import MapKit
import Testing
@testable import towerbird

struct BBoxTests {
    @Test func aSnappedBoxCoversTheViewOnAPowerOfTwoGrid() {
        let box = BBox(west: 20.95, south: 52.20, east: 21.05, north: 52.26)
        let snapped = box.snapped(divisions: 4)

        #expect(snapped.contains(box))
        let grid = 1.0 / 64
        for edge in [snapped.west, snapped.south, snapped.east, snapped.north] {
            #expect(abs(remainder(edge, grid)) < 1e-12)
        }
        #expect(snapped == BBox(west: 20.953, south: 52.199, east: 21.048, north: 52.261).snapped(divisions: 4))
    }

    @Test func aBoxWiderThanTheSpanIsTrimmedAroundItsPlace() {
        let place = CLLocationCoordinate2D(latitude: 50, longitude: 19)
        let span = MKCoordinateSpan(latitudeDelta: 0.06, longitudeDelta: 0.05)
        let wide = BBox(west: 19, south: 50, east: 19.4, north: 50.02).trimmed(to: span, keeping: place)

        #expect(wide.contains(place))
        #expect(abs(wide.east - wide.west - 0.05) < 1e-9)
        #expect(wide.south == 50 && wide.north == 50.02)
    }

    @Test func aViewAcross180HoldsPointsOnBothSides() {
        let box = BBox(west: 170, south: -20, east: 190, north: -10)

        #expect(box.contains(CLLocationCoordinate2D(latitude: -15, longitude: -179)))
        #expect(box.contains(CLLocationCoordinate2D(latitude: -15, longitude: 179)))
        #expect(!box.contains(CLLocationCoordinate2D(latitude: -15, longitude: -169)))
        #expect(!box.contains(CLLocationCoordinate2D(latitude: -25, longitude: -179)))
    }

    @Test func aViewInsideTheWorldIsSentWithFiveDecimals() {
        #expect(BBox(west: 20.94971, south: 52.19971, east: 21.05029, north: 52.26025).query == "20.94971,52.19971,21.05029,52.26025")
        #expect(BBox(west: -0.123456, south: -45.5, east: 179.999999, north: 0).query == "-0.12346,-45.50000,180.00000,0.00000")
    }

    @Test func aViewAcross180IsSentWrappedWithWestPastEast() {
        #expect(BBox(west: 170, south: -20, east: 190, north: -10).query == "170.00000,-20.00000,-170.00000,-10.00000")
        #expect(BBox(west: -190, south: -20, east: -170, north: -10).query == "170.00000,-20.00000,-170.00000,-10.00000")
        #expect(BBox(west: -200, south: -95, east: 200, north: 95).query == "-180.00000,-90.00000,180.00000,90.00000")
    }

    @Test func boxesMeetAcross180FromEitherSide() {
        let fiji = BBox(west: 177, south: -20, east: -178, north: -15)

        #expect(BBox(west: 179, south: -18, east: 181, north: -17).intersects(fiji))
        #expect(BBox(west: -179, south: -18, east: -177, north: -17).intersects(fiji))
        #expect(!BBox(west: 170, south: -18, east: 175, north: -17).intersects(fiji))
        #expect(!BBox(west: 179, south: -30, east: 181, north: -25).intersects(fiji))
    }

    @Test func aMarginReachesANeighbourJustOutside() {
        let country = BBox(west: 14, south: 49, east: 24, north: 55)
        let view = BBox(west: 24.5, south: 50, east: 25.5, north: 51)

        #expect(!view.intersects(country))
        #expect(view.intersects(country.expanded(by: 1)))
    }

    @Test func aGridNeverReachesPastThePoles() {
        let aligned = BBox(west: 10.1, south: -89.9, east: 10.2, north: 89.9).aligned(toGrid: 0.25)

        #expect(aligned == BBox(west: 10, south: -90, east: 10.25, north: 90))
    }
}
