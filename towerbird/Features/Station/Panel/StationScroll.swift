import SwiftUI

@MainActor
final class StationScroll {
    private(set) var offset: CGFloat = 0
    private var headerTop: CGFloat = 0

    func keep(_ offset: CGFloat, headerTop: CGFloat) {
        self.offset = max(offset, 0)
        self.headerTop = headerTop
    }

    // In a sheet the page has a map above its header
    func offset(headerTop: CGFloat) -> CGFloat {
        if headerTop == self.headerTop { return offset }
        return offset > self.headerTop ? offset - self.headerTop + headerTop : 0
    }

    func startOver() {
        offset = 0
    }
}

extension View {
    func keepsScroll(in scroll: StationScroll, headerTop: CGFloat) -> some View {
        modifier(KeptScroll(scroll: scroll, headerTop: headerTop))
    }
}

private struct KeptScroll: ViewModifier {
    private struct Extent: Equatable {
        let offset: CGFloat
        let furthest: CGFloat
    }

    let scroll: StationScroll
    let headerTop: CGFloat

    @State private var position = ScrollPosition(idType: Never.self)
    @State private var isRestoring: Bool

    private static let settleTime: Duration = .milliseconds(300)

    init(scroll: StationScroll, headerTop: CGFloat) {
        self.scroll = scroll
        self.headerTop = headerTop
        _isRestoring = State(initialValue: scroll.offset > 0)
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Extent.self) { geometry in
                let insets = geometry.contentInsets
                return Extent(
                    offset: geometry.contentOffset.y + insets.top,
                    furthest: max(geometry.contentSize.height + insets.top + insets.bottom - geometry.containerSize.height, 0)
                )
            } action: { _, extent in
                if isRestoring {
                    restore(in: extent)
                } else {
                    scroll.keep(extent.offset, headerTop: headerTop)
                }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting, isRestoring { isRestoring = false }
            }
            .task {
                guard isRestoring else { return }
                try? await Task.sleep(for: Self.settleTime)
                isRestoring = false
            }
    }

    // The page reaches its full height over several layouts, so one scroll can fall short
    private func restore(in extent: Extent) {
        let offset = min(scroll.offset(headerTop: headerTop), extent.furthest)
        guard abs(offset - extent.offset) > 0.5 else { return }
        withTransaction(\.disablesAnimations, true) { position.scrollTo(y: offset) }
    }
}
