import SwiftUI

struct MapLayout: Equatable {
    enum Container {
        case bottomSheet, leadingSheet, sidePanel
    }

    var window = WindowLayout.narrow
    var isPad = false
    var isShort = false
    var barsEdge: HorizontalEdge?
    var islandEdge: HorizontalEdge?
    var fold: CGRect?
    var camera: CGRect?
    var hasLeadingSheets = true

    static let trailingMargin: CGFloat = 16

    private static let pageMargin: CGFloat = 8
    private static let controlsRoom: CGFloat = 60
    private static let rowHeight: CGFloat = 44
    private static let belowPadTabs: CGFloat = 96
    private static let usualCameraCenter: CGFloat = 47.5
    private static let cornerClearance: CGFloat = 12
    private static let overHomeIndicator: CGFloat = -14
    private static let foldClearance: CGFloat = 12
    private static let cardShare: CGFloat = 2 / 3
    private static let halfScreenCardShare: CGFloat = 0.8

    var container: Container {
        if window == .wide { return hasLeadingSheets ? .leadingSheet : .sidePanel }
        return isSideways ? .sidePanel : .bottomSheet
    }

    var countEdge: VerticalEdge {
        !isPad && window == .narrow && barsEdge == nil ? .top : .bottom
    }

    var showsControlsInRow: Bool { barsEdge == .trailing }

    func arrangement(in space: MapSpace) -> MapArrangement {
        let controls = Self.controlsRoom - controlsOffset(in: space).width
        let folded = foldedSides(in: space, controlsRoom: showsControlsInRow ? 0 : controls)
        let panel = UIEdgeInsets(top: 0, left: panelMargin + MapPanelRoom.width, bottom: 0, right: showsControlsInRow ? 0 : controls)
        return MapArrangement(
            sidePanel: container == .bottomSheet ? nil : folded ?? panel,
            foldedSides: folded,
            furniture: MapFurniture(countEdge: countEdge, controlsRoom: controls, topRoom: isTallClosedDuo ? topMargin + Self.rowHeight : 0)
        )
    }

    private func foldedSides(in space: MapSpace, controlsRoom: CGFloat) -> UIEdgeInsets? {
        guard let bentFold else { return nil }
        return switch bentFold {
        case let .book(fold): UIEdgeInsets(top: 0, left: fold.maxX - space.safeArea.leading, bottom: 0, right: controlsRoom)
        case let .laptop(fold): UIEdgeInsets(top: 0, left: 0, bottom: space.size.height - fold.minY - space.safeArea.bottom, right: controlsRoom)
        }
    }

    // iOS insets both sides in landscape, but the island is only on one
    func controlsOffset(in space: MapSpace) -> CGSize {
        guard isPhoneSideways, space.safeArea.trailing > 0, let islandEdge else { return .zero }
        return switch islandEdge {
        case .leading: CGSize(width: space.safeArea.trailing, height: Self.cornerClearance)
        case .trailing: CGSize(width: Self.trailingMargin, height: 0)
        }
    }

    func hidesTabs(whenOpen isOpen: Bool, isExpanded: @autoclosure () -> Bool) -> Bool {
        isOpen && (isUprightDuo || (isPhoneSideways && isExpanded()))
    }

    func panelRoom(in space: MapSpace, staysAboveBars: Bool = false) -> MapPanelRoom {
        let bottom: CGFloat = staysAboveBars ? space.safeArea.bottom + Self.pageMargin : isPad ? 21 : Self.pageMargin
        let page = MapPanelRoom.Span(top: pageTop(in: space), bottom: bottom)
        let pageHeight = max(space.size.height - page.top - page.bottom, 0)
        let cardBottom = isPhoneSideways ? space.safeArea.bottom + Self.pageMargin : bottom
        let tallestCard = isSideways
            ? max(space.size.height - 16 - cardBottom, 0)
            : pageHeight * (isLaptop ? Self.halfScreenCardShare : Self.cardShare)
        return MapPanelRoom(leading: space.safeArea.leading + panelMargin, page: page, pageHeight: pageHeight, cardBottom: cardBottom, tallestCard: tallestCard)
    }

    private func pageTop(in space: MapSpace) -> CGFloat {
        if isSideways { return Self.pageMargin }
        if case let .laptop(fold) = bentFold { return fold.maxY + Self.pageMargin }
        // Search stands outside the bars, so the tabs aren't in its safe area
        if container == .leadingSheet, isPad { return max(space.safeArea.top, Self.belowPadTabs) - 12 }
        return max(space.safeArea.top, Self.pageMargin)
    }

    var topMargin: CGFloat {
        if isTallClosedDuo { return (camera?.midY ?? Self.usualCameraCenter) - Self.rowHeight / 2 }
        return switch barsEdge {
        case .trailing: window == .wide ? 18 : 71
        case .leading: 12
        case nil: isPhoneSideways ? 8 : 6
        }
    }

    func bottomMargin(hidesTabs: Bool, beside sides: UIEdgeInsets) -> CGFloat {
        if sides.bottom > 0 { return sides.bottom + Self.foldClearance }
        if barsEdge != nil || (isUprightDuo && hidesTabs) { return Self.overHomeIndicator }
        return isPad && window == .wide ? 0 : 12
    }

    func leadingMargin(besidePanel: Bool) -> CGFloat {
        !besidePanel && (barsEdge != nil || (isPad && window == .wide)) ? 20 : 16
    }

    private enum Fold {
        case book(CGRect), laptop(CGRect)
    }

    private var bentFold: Fold? {
        guard window == .wide, let fold else { return nil }
        return fold.height > fold.width ? .book(fold) : .laptop(fold)
    }

    private var isLaptop: Bool {
        if case .laptop = bentFold { true } else { false }
    }

    private var isSideways: Bool { !isPad && window == .narrow && isShort }
    var isPhoneSideways: Bool { isSideways && barsEdge == nil }
    private var isTallClosedDuo: Bool { !isPad && window == .narrow && !isShort && barsEdge == .trailing }
    private var isUprightDuo: Bool { !isPad && window == .wide && barsEdge == nil }

    private var panelMargin: CGFloat {
        if isPad { return 24 }
        // At 0, a NavigationStack in the panel grows into the safe area and hides its buttons
        return isPhoneSideways ? 1 : 8
    }
}

struct MapArrangement: Equatable {
    var sidePanel: UIEdgeInsets?
    var foldedSides: UIEdgeInsets?
    var furniture = MapFurniture()
}

struct MapSpace: Equatable {
    var size = CGSize.zero
    var safeArea = EdgeInsets()
}

struct MapPanelRoom: Equatable {
    struct Span: Equatable {
        let top: CGFloat
        let bottom: CGFloat
    }

    static let width: CGFloat = 380

    let leading: CGFloat
    let page: Span
    let pageHeight: CGFloat
    let cardBottom: CGFloat
    let tallestCard: CGFloat

    var windowHeight: CGFloat { page.top + pageHeight + page.bottom }

    func cardHeight(fitting contentHeight: CGFloat?) -> CGFloat {
        min(contentHeight ?? tallestCard, tallestCard)
    }
}

extension WindowLayoutKeeper {
    var map: MapLayout {
        MapLayout(window: layout, isPad: UIDevice.current.userInterfaceIdiom == .pad, isShort: isShort, barsEdge: barsEdge, islandEdge: islandEdge, fold: fold, camera: camera, hasLeadingSheets: Self.hasLeadingSheets)
    }

    private static var hasLeadingSheets: Bool {
        if #available(iOS 27, *) { true } else { false }
    }
}
