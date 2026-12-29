import SwiftUI

enum MapPanelPlace: Equatable {
    case bottomSheet
    case leadingSheet(MapPanelRoom)
    case sidePanel(MapPanelRoom)

    var room: MapPanelRoom? {
        switch self {
        case .bottomSheet: nil
        case let .leadingSheet(room), let .sidePanel(room): room
        }
    }

    var isLeadingSheet: Bool {
        if case .leadingSheet = self { true } else { false }
    }

    var isSidePanel: Bool {
        if case .sidePanel = self { true } else { false }
    }
}

extension EnvironmentValues {
    @Entry var mapPanelPlace = MapPanelPlace.bottomSheet

    var isBesideMap: Bool { mapPanelPlace.room != nil }
}

extension View {
    @ViewBuilder
    func leadingSheet() -> some View {
        if #available(iOS 27, *) {
            presentationPlacement(.leading)
                .presentationSizing(PanelSizing())
        } else {
            self
        }
    }

    func sidePanelPage(isClear: Bool = false) -> some View {
        modifier(SidePanelPage(isClear: isClear))
    }
}

extension Set<PresentationDetent> {
    // With a single height, a leading sheet floats in the middle
    static func fixed(_ height: CGFloat) -> Self { [.height(height), .height(height - 1)] }
}

private struct PanelSizing: PresentationSizing {
    func proposedSize(for root: PresentationSizingRoot, context: PresentationSizingContext) -> ProposedViewSize {
        ProposedViewSize(width: MapPanelRoom.width, height: nil)
    }
}

// Outside a sheet, a NavigationStack paints pages white and insets for a Duo's bars wherever it is
private struct SidePanelPage: ViewModifier {
    let isClear: Bool

    @Environment(AppModel.self) private var app
    @Environment(\.mapPanelPlace) private var place

    func body(content: Content) -> some View {
        if !place.isSidePanel {
            content
        } else if isClear {
            filling(content)
                .containerBackground(.clear, for: .navigation)
        } else {
            filling(content)
        }
    }

    // A Duo reserves room for its bars twice here, so the page keeps its own width
    private func filling(_ content: Content) -> some View {
        content
            .frame(width: MapPanelRoom.width)
            .frame(maxWidth: .infinity, alignment: app.window.barsEdge == .leading ? .trailing : .leading)
            .ignoresSafeArea(.container, edges: .horizontal)
            .background { RaisedNavigation() }
    }
}
