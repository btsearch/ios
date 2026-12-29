import SwiftUI

struct GrowingStationSheet<Card: View>: View {
    let page: StationPage
    let isExpanded: Bool
    let fitHeight: (CGFloat) -> Void
    let close: () -> Void
    @ViewBuilder let card: (_ fitHeight: @escaping (CGFloat) -> Void) -> Card

    @Environment(AppModel.self) private var app
    @State private var cardHeight: CGFloat?
    @State private var sheetHeight: CGFloat = 0
    @State private var restHeight: CGFloat?
    @State private var isPreviewingViewer = false

    private static var restTolerance: CGFloat { 8 }
    private static var revealDistance: CGFloat { 24 }
    private static var settleDelay: Duration { .milliseconds(250) }
    private static var swap: Animation { .easeInOut(duration: 0.2) }

    private var showsViewer: Bool { isExpanded || isPreviewingViewer }

    var body: some View {
        ZStack(alignment: .top) {
            card(cardDidFit)
                .steadyTextColors()
                // Stays drawn under the viewer, or its menus would flash in
                .allowsHitTesting(!showsViewer)
                .accessibilityHidden(showsViewer)

            if showsViewer {
                viewer
                    .transition(.opacity)
            }
        }
        .animation(Self.swap, value: showsViewer)
        .onChange(of: showsViewer) { if showsViewer { page.startOver() } }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetDidResize(to: $0) }
        .environment(\.isOverMap, true)
        .task(id: sheetHeight) {
            try? await Task.sleep(for: Self.settleDelay)
            guard !Task.isCancelled else { return }
            sheetDidSettle()
        }
        .onChange(of: isExpanded) { isPreviewingViewer = false }
    }

    private var viewer: some View {
        PageStackView(pages: app.mapStore.sheetPages) {
            StationPageView(page: page)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close", systemImage: "xmark", action: close)
                    }
                }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private func cardDidFit(_ height: CGFloat) {
        if height != cardHeight { restHeight = nil }
        cardHeight = height
        fitHeight(height)
    }

    private func sheetDidResize(to height: CGFloat) {
        sheetHeight = height
        guard !isExpanded, app.mapStore.panel == nil, let restHeight else { return }
        if height <= restHeight + Self.restTolerance {
            if isPreviewingViewer { isPreviewingViewer = false }
        } else if height > restHeight + Self.revealDistance, !isPreviewingViewer {
            isPreviewingViewer = true
        }
    }

    // Resting below full height can only mean the fitted height
    private func sheetDidSettle() {
        guard !isExpanded, app.mapStore.panel == nil else { return }
        restHeight = sheetHeight
        if isPreviewingViewer { isPreviewingViewer = false }
    }
}
