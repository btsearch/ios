import CoreGraphics
import Testing
@testable import towerbird

@MainActor
struct TrailsStatusTrackerTests {
    private final class Reports {
        var statuses: [TrailsStatus] = []
    }

    private let reports = Reports()
    private let tracker: TrailsStatusTracker

    init() {
        let reports = reports
        tracker = TrailsStatusTracker { reports.statuses.append($0) }
    }

    @Test
    func aFailureClearsOnACleanIdle() {
        _ = tracker.layerChanged(isShown: true, tilesChanged: true)
        _ = tracker.tileFailed(sourceKey: "1", drawnSourceKey: "1")

        #expect(tracker.idle() == .cancel)
        #expect(tracker.status == .failed)
        #expect(tracker.idle() == .schedule)
        tracker.checked(drewAny: true)
        #expect(reports.statuses == [.shown, .failed, .shown])
    }

    @Test
    func anErrorFromAReplacedSourceIsIgnored() {
        _ = tracker.layerChanged(isShown: true, tilesChanged: true)

        #expect(tracker.tileFailed(sourceKey: "1", drawnSourceKey: "2") == .keep)
        #expect(tracker.tileFailed(sourceKey: nil, drawnSourceKey: "1") == .keep)
        #expect(tracker.idle() == .schedule)
        #expect(tracker.status == .shown)
    }

    @Test
    func anErrorWhileHiddenIsIgnored() {
        _ = tracker.layerChanged(isShown: false, tilesChanged: true)

        #expect(tracker.tileFailed(sourceKey: "1", drawnSourceKey: "1") == .keep)
        #expect(tracker.status == .shown)
    }

    @Test
    func belowTheMinimumZoomTheStatusGoesBackToShown() {
        _ = tracker.layerChanged(isShown: true, tilesChanged: true)
        _ = tracker.idle()
        tracker.checked(drewAny: false)
        #expect(tracker.status == .noneHere)

        tracker.belowMinZoom()
        #expect(tracker.status == .shown)

        _ = tracker.tileFailed(sourceKey: "1", drawnSourceKey: "1")
        _ = tracker.idle()
        _ = tracker.idle()
        #expect(tracker.status == .failed)
        tracker.belowMinZoom()
        #expect(tracker.status == .shown)
    }

    @Test
    func aFilterOnlyChangeSchedulesAFreshCheck() {
        _ = tracker.layerChanged(isShown: true, tilesChanged: true)
        _ = tracker.idle()
        tracker.checked(drewAny: true)

        #expect(tracker.layerChanged(isShown: true, tilesChanged: false) == .schedule)
        tracker.checked(drewAny: false)
        #expect(tracker.status == .noneHere)
    }

    @Test
    func aFilterOnlyChangeKeepsAFailure() {
        _ = tracker.layerChanged(isShown: true, tilesChanged: true)
        _ = tracker.tileFailed(sourceKey: "1", drawnSourceKey: "1")
        _ = tracker.idle()

        #expect(tracker.layerChanged(isShown: true, tilesChanged: false) == .keep)
        #expect(tracker.status == .failed)
    }

    @Test
    func newTilesClearAFailure() {
        _ = tracker.layerChanged(isShown: true, tilesChanged: true)
        _ = tracker.tileFailed(sourceKey: "1", drawnSourceKey: "1")

        #expect(tracker.layerChanged(isShown: true, tilesChanged: true) == .cancel)
        #expect(tracker.status == .shown)
        #expect(tracker.idle() == .schedule)
    }

    @Test
    func probesCheckTheMiddleOfEachQuarterBeforeTheWholeArea() {
        let area = CGRect(x: 0, y: 100, width: 400, height: 600)
        let boxes = TrailsProbe.boxes(in: area)
        #expect(boxes.count == 5)
        #expect(boxes[0] == CGRect(x: 50, y: 175, width: 100, height: 150))
        #expect(boxes[3] == CGRect(x: 250, y: 475, width: 100, height: 150))
        #expect(boxes.last == area)
        #expect(TrailsProbe.boxes(in: .zero).isEmpty)
    }
}
