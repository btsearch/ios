import SwiftUI

struct MapPanelShape: Equatable {
    var resting: CGFloat
    var full: CGFloat?
    // Dragged below this, a tool closes and shows the station behind it
    var closing: CGFloat?
    var isPage = false

    enum Stop {
        case closed, resting, full
    }

    func stop(at height: CGFloat) -> Stop? {
        if height < resting / 2 { return .closed }
        guard let full, full > resting else { return nil }
        return height > (resting + full) / 2 ? .full : .resting
    }
}

struct MapPanel: View {
    let room: MapPanelRoom

    @Environment(AppModel.self) private var app
    @Environment(\.mapPanelPlace) private var place
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settledHeight: CGFloat?
    @State private var leavingHeight: CGFloat?

    private static let crossFade = Animation.easeInOut(duration: 0.2)
    private static let closingDistance: CGFloat = 60
    private static let settleDelay = Duration.milliseconds(500)

    var body: some View {
        let store = app.mapStore
        let tool = store.presentedPanel
        let shape = shape
        ZStack(alignment: .top) {
            if let tool {
                MapToolPanel(tool: tool)
                    .id(tool)
                    .transition(.opacity)
            } else {
                // Its own container, or the station's slide would run here too
                ZStack {
                    FittedSelection(presented: store.presented, contentHeight: selectionHeight)
                }
                .transition(.opacity)
            }
        }
        // Without a minimum, tall content is centered and loses its top
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .animation(reduceMotion ? nil : Self.crossFade, value: tool)
        .keyCommand("Close", .cancelAction) { app.mapStore.closePanel() }
        .modifier(MapPanelFrame(room: room, shape: shape, leavingHeight: leavingHeight, isExpanded: isExpanded))
        .task(id: shape.resting) {
            try? await Task.sleep(for: Self.settleDelay)
            if !Task.isCancelled { settledHeight = shape.resting }
        }
        .task(id: shownHeight) {
            try? await Task.sleep(for: Self.settleDelay)
            if !Task.isCancelled { leavingHeight = shownHeight }
        }
    }

    private var shownHeight: CGFloat {
        let shape = shape
        return isExpanded.wrappedValue ? shape.full ?? shape.resting : shape.resting
    }

    private var shape: MapPanelShape {
        let store = app.mapStore
        guard let tool = store.presentedPanel else {
            return MapPanelShape(resting: cardHeight(estimate: settledHeight), full: room.pageHeight)
        }
        let fit = store.panelFits[.tool(tool)]
        let isPage = tool == .filters
        let resting = isPage ? room.pageHeight : room.cardHeight(fitting: fit?.height ?? settledHeight)
        return MapPanelShape(
            resting: resting,
            full: fit?.offersMore == true ? room.pageHeight : nil,
            closing: store.selection == nil ? nil : min(cardHeight(estimate: nil), resting - Self.closingDistance),
            isPage: isPage
        )
    }

    private func cardHeight(estimate: CGFloat?) -> CGFloat {
        guard let presented = app.mapStore.presented, presented.selection.isPlace else { return room.tallestCard }
        return room.cardHeight(fitting: app.mapStore.panelFits[MapPanelContent(presented)]?.height ?? estimate)
    }

    private var selectionHeight: Binding<CGFloat?> {
        let store = app.mapStore
        return Binding {
            store.presented.flatMap { store.panelFits[MapPanelContent($0)]?.height }
        } set: { height in
            if let height, let presented = store.presented { store.panelContent(MapPanelContent(presented), didFit: MapPanelFit(height: height)) }
        }
    }

    private var isExpanded: Binding<Bool> {
        let store = Bindable(app.mapStore)
        return switch app.mapStore.presentedPanel {
        case nil: store.isSheetExpanded
        case .coverage, .layers: store.isPanelExpanded
        case .filters, .trails: .constant(false)
        }
    }
}

private struct MapPanelFrame: ViewModifier {
    let room: MapPanelRoom
    let shape: MapPanelShape
    let leavingHeight: CGFloat?
    @Binding var isExpanded: Bool

    @Environment(AppModel.self) private var app
    @Environment(\.mapPanelPlace) private var place

    func body(content: Content) -> some View {
        if place.isSidePanel {
            content
                .modifier(SidePanelFrame(room: room, shape: shape, isExpanded: $isExpanded))
        } else {
            let resting = PresentationDetent.height(shape.resting)
            let full = shape.full.map { PresentationDetent.height($0) }
            content
                .presentationDetents(detents, selection: Binding(
                    get: { isExpanded ? full ?? resting : resting },
                    set: { detent in
                        if let closing = shape.closing, detent == .height(closing) {
                            app.mapStore.closePanel()
                        } else {
                            isExpanded = detent == full
                        }
                    }
                ))
                .presentationBackgroundInteraction(.enabled(upThrough: .height(tallest)))
                .presentationContentInteraction(.resizes)
                .presentationDragIndicator(shape.isPage ? .hidden : .visible)
                .interactiveDismissDisabled(shape.closing != nil)
                .leadingSheet()
        }
    }

    // Anything taller dims the map, even while the panel shrinks
    private var tallest: CGFloat {
        max(shape.full ?? shape.resting, leavingHeight ?? 0)
    }

    private var detents: Set<PresentationDetent> {
        var detents = shape.full.map { [.height(shape.resting), .height($0)] } ?? Set.fixed(shape.resting)
        if let closing = shape.closing { detents.insert(.height(closing)) }
        // The sheet jumps if the height it's leaving is gone at once
        if let leavingHeight { detents.insert(.height(leavingHeight)) }
        return detents
    }
}
