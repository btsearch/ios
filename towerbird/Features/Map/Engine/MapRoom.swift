import MapLibre
import SwiftUI

enum MapCover: Equatable {
    case uncovered
    case sheet(contentHeight: CGFloat?)
    // Counted from the safe area
    case side(UIEdgeInsets)
}

struct MapFurniture: Equatable {
    var countEdge = VerticalEdge.top
    // Counted from the safe area, so negative where the buttons sit in it
    var controlsRoom: CGFloat = 60
    // Counted from the top of the map
    var topRoom: CGFloat = 0
}

struct MapRoom: Equatable {
    let size: CGSize
    let safeArea: UIEdgeInsets
    // The map's safe area includes the tab bar, which a sheet covers
    let windowBottom: CGFloat

    private static let sheetShare: CGFloat = 0.5
    private static let topBarClearance: CGFloat = 54
    private static let centerMargins = UIEdgeInsets(top: 12, left: 0, bottom: 28, right: 0)
    private static let fitMargins = UIEdgeInsets(top: 56, left: 40, bottom: 40, right: 0)
    private static let countRoom = UIEdgeInsets(top: 52, left: 0, bottom: 20, right: 0)
    private static let sideMargin: CGFloat = 16
    private static let stripRoom: CGFloat = 64

    func sheetHeight(fitting contentHeight: CGFloat) -> CGFloat? {
        contentHeight < size.height * Self.sheetShare ? contentHeight : nil
    }

    func edges(under cover: MapCover) -> UIEdgeInsets {
        var edges = safeArea
        edges.top = max(safeArea.top, Self.topBarClearance)
        switch cover {
        case .uncovered: break
        case let .sheet(contentHeight):
            let half = size.height * Self.sheetShare
            edges.bottom = min(contentHeight ?? half, half) + windowBottom
        case let .side(panel):
            edges.left += panel.left
            edges.right += panel.right
            edges.bottom += panel.bottom
        }
        return edges
    }

    func area(under cover: MapCover) -> CGRect {
        let edges = edges(under: cover)
        let width = size.width - edges.left - edges.right
        let height = size.height - edges.top - edges.bottom
        guard width > 0, height > 0 else { return CGRect(origin: .zero, size: size) }
        return CGRect(x: edges.left, y: edges.top, width: width, height: height)
    }

    func center(under cover: MapCover, around furniture: MapFurniture = MapFurniture()) -> CGPoint? {
        let edges = edges(under: cover)
        let left = edges.left
        let right = size.width - edges.right
        let top = max(edges.top, furniture.topRoom) + Self.centerMargins.top
        let bottom = size.height - edges.bottom - Self.centerMargins.bottom
        guard right > left, bottom > top else { return nil }
        return CGPoint(x: (left + right) / 2, y: (top + bottom) / 2)
    }

    func landingOffset(under cover: MapCover) -> CGVector {
        switch cover {
        case .uncovered: return .zero
        case .sheet: return CGVector(dx: 0, dy: -size.height * Self.sheetShare / 2)
        case .side:
            guard let center = center(under: cover) else { return .zero }
            return CGVector(dx: center.x - size.width / 2, dy: center.y - size.height / 2)
        }
    }

    func crosshair(beside sides: UIEdgeInsets) -> CGPoint {
        let edges = edges(under: .side(sides))
        return CGPoint(x: (edges.left + size.width - edges.right) / 2, y: (size.height - (sides.bottom > 0 ? edges.bottom : 0)) / 2)
    }

    func listPadding(under cover: MapCover, around furniture: MapFurniture) -> UIEdgeInsets {
        var padding = fitPadding(under: cover, around: furniture)
        padding.top += Self.fitMargins.top + (furniture.countEdge == .top ? Self.countRoom.top : 0)
        padding.bottom += bottomFitMargin(around: furniture)
        return padding
    }

    func coveragePadding(under cover: MapCover, around furniture: MapFurniture) -> UIEdgeInsets {
        var padding = fitPadding(under: cover, around: furniture)
        padding.top += Self.centerMargins.top
        if case .sheet = cover {
            padding.bottom += Self.centerMargins.bottom
        } else {
            padding.bottom += bottomFitMargin(around: furniture) + Self.stripRoom
        }
        return padding
    }

    private func bottomFitMargin(around furniture: MapFurniture) -> CGFloat {
        Self.fitMargins.bottom + (furniture.countEdge == .bottom ? Self.countRoom.bottom : 0)
    }

    private func fitPadding(under cover: MapCover, around furniture: MapFurniture) -> UIEdgeInsets {
        var padding = edges(under: cover)
        padding.top = max(padding.top, furniture.topRoom)
        padding.left += Self.fitMargins.left
        padding.right = max(padding.right, safeArea.right + furniture.controlsRoom) + Self.sideMargin
        return padding
    }
}

extension MLNMapView {
    var room: MapRoom {
        MapRoom(size: bounds.size, safeArea: safeAreaInsets, windowBottom: window?.safeAreaInsets.bottom ?? 0)
    }

    func crosshairCoordinate(beside sides: UIEdgeInsets) -> CLLocationCoordinate2D {
        convert(room.crosshair(beside: sides), toCoordinateFrom: self)
    }
}
