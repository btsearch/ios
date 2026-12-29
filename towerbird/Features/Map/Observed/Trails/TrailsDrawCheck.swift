import MapLibre
import UIKit

@MainActor
final class TrailsDrawCheck {
    private static let delay = Duration.milliseconds(300)

    private let report: (TrailsStatus) -> Void
    private lazy var tracker = TrailsStatusTracker { [weak self] status in
        DispatchQueue.main.async { self?.report(status) }
    }
    private var check: Task<Void, Never>?
    private weak var mapView: MLNMapView?
    private var drawnSourceKey: String?
    private var isShown = false
    private var coveredSides = UIEdgeInsets.zero

    init(report: @escaping (TrailsStatus) -> Void) {
        self.report = report
    }

    func layerChanged(_ layer: TrailsLayer?, tilesChanged: Bool, in mapView: MLNMapView) {
        self.mapView = mapView
        drawnSourceKey = layer?.sourceKey
        isShown = layer != nil
        apply(tracker.layerChanged(isShown: isShown, tilesChanged: tilesChanged))
    }

    func coverSides(_ sides: UIEdgeInsets) {
        coveredSides = sides
        apply(tracker.layerChanged(isShown: isShown, tilesChanged: false))
    }

    func idle(in mapView: MLNMapView) {
        self.mapView = mapView
        apply(tracker.idle())
    }

    func regionIsChanging() {
        cancel()
    }

    func tileFailed(_ failure: MapTileFailure) {
        apply(tracker.tileFailed(sourceKey: failure.trailsSourceKey, drawnSourceKey: drawnSourceKey))
    }

    private func apply(_ next: TrailsCheck) {
        guard next != .keep else { return }
        cancel()
        guard next == .schedule else { return }
        check = Task { [weak self] in
            try? await Task.sleep(for: Self.delay)
            guard !Task.isCancelled else { return }
            self?.checkDrawn()
        }
    }

    private func cancel() {
        check?.cancel()
        check = nil
    }

    // Idle means every tile has loaded, so no square means nobody measured here
    private func checkDrawn() {
        guard isShown, let mapView, mapView.style != nil else { return }
        guard mapView.zoomLevel >= TrailsLayer.minZoom else {
            tracker.belowMinZoom()
            return
        }
        let area = mapView.room.area(under: .side(coveredSides))
        let drawsAny = TrailsProbe.boxes(in: area).contains { box in
            !mapView.visibleFeatures(in: box, styleLayerIdentifiers: [TrailsTiles.layerID]).isEmpty
        }
        tracker.checked(drewAny: drawsAny)
    }
}

enum TrailsProbe {
    static func boxes(in area: CGRect) -> [CGRect] {
        guard !area.isEmpty else { return [] }
        let width = area.width / 2
        let height = area.height / 2
        let quarters = [(0, 0), (1, 0), (0, 1), (1, 1)].map { column, row in
            CGRect(x: area.minX + CGFloat(column) * width + width / 4, y: area.minY + CGFloat(row) * height + height / 4, width: width / 2, height: height / 2)
        }
        return quarters + [area]
    }
}
