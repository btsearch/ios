import CoreLocation
import UIKit

@MainActor
final class CameraPlacement {
    private enum Target {
        case place(CLLocationCoordinate2D)
        case list([CLLocationCoordinate2D])
    }

    private enum Reveal {
        case awaitingSheet, awaitingPin, done
    }

    private(set) var sidePanel: UIEdgeInsets?
    private var foldedSides: UIEdgeInsets?
    private var selectionSheetHeight: CGFloat?
    private var coverageSheetHeight: CGFloat?
    private var reveal = Reveal.awaitingSheet
    private var target: Target?

    private let controller: MapController
    private let coverage: CoverageStore

    init(controller: MapController, coverage: CoverageStore) {
        self.controller = controller
        self.coverage = coverage
    }

    var expectedCover: MapCover {
        sidePanel.map { .side($0) } ?? .sheet(contentHeight: nil)
    }

    func arrange(_ arrangement: MapArrangement) {
        controller.furniture = arrangement.furniture
        sidePanel = arrangement.sidePanel
        foldedSides = arrangement.foldedSides
    }

    func coverSides(isOpen: Bool, isMeasuring: Bool) {
        let sides = (isOpen ? sidePanel : isMeasuring ? foldedSides : nil) ?? .zero
        guard sides != controller.coveredSides else { return }
        controller.coveredSides = sides
        placeAgain(animated: true)
    }

    func coverageSheetDidFit(_ contentHeight: CGFloat?) {
        coverageSheetHeight = contentHeight
        if sidePanel == nil, let frame = coverage.frame { fit(frame) }
    }

    func selectionSheetDidFit(_ contentHeight: CGFloat, showing coordinate: CLLocationCoordinate2D?, isExpanded: Bool) {
        selectionSheetHeight = contentHeight
        guard reveal == .awaitingSheet, !isExpanded else { return }
        guard let coordinate else {
            reveal = .awaitingPin
            return
        }
        reveal = .done
        place(coordinate, underSheetOf: contentHeight)
    }

    func pinDidLoad(at coordinate: CLLocationCoordinate2D, isSheetExpanded: Bool) {
        guard reveal == .awaitingPin else { return }
        reveal = .done
        guard let height = selectionSheetHeight, !isSheetExpanded else { return }
        place(coordinate, underSheetOf: height)
    }

    func awaitSheet() {
        reveal = .awaitingSheet
        forgetPlace()
    }

    func forgetPlace() {
        if case .place = target { target = nil }
    }

    func forgetTarget() {
        target = nil
    }

    func release() {
        coverage.dropFrame()
        target = nil
        if reveal == .awaitingPin { reveal = .done }
    }

    func fit(_ frame: CoverageStore.Frame, animated: Bool = true) {
        target = nil
        controller.fit(frame.outlines, around: frame.station, minimumZoom: CoverageLayer.widestFitZoom, under: cover(bySheetOf: coverageSheetHeight), animated: animated)
    }

    func fitList(_ coordinates: [CLLocationCoordinate2D], animated: Bool = true) {
        target = .list(coordinates)
        controller.fit(coordinates, under: cover(bySheetOf: nil), animated: animated)
    }

    func mapDidResize() {
        placeAgain(animated: false)
        // The sheet measures itself again in the new size
        if case .place = target { reveal = .awaitingSheet }
    }

    private func place(_ coordinate: CLLocationCoordinate2D, underSheetOf height: CGFloat) {
        target = .place(coordinate)
        controller.reveal(coordinate, under: cover(bySheetOf: height))
    }

    private func placeAgain(animated: Bool) {
        if let frame = coverage.frame {
            fit(frame, animated: animated)
            return
        }
        switch target {
        case let .place(coordinate): controller.reveal(coordinate, under: cover(bySheetOf: selectionSheetHeight), animated: animated)
        case let .list(coordinates): fitList(coordinates, animated: animated)
        case nil: break
        }
    }

    private func cover(bySheetOf contentHeight: CGFloat?) -> MapCover {
        if sidePanel != nil { return .side(controller.coveredSides) }
        return contentHeight.map { .sheet(contentHeight: $0) } ?? .uncovered
    }
}
