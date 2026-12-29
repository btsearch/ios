import SwiftUI

struct SidePanelFrame: ViewModifier {
    let room: MapPanelRoom
    let shape: MapPanelShape
    @Binding var isExpanded: Bool

    @Environment(AppModel.self) private var app
    @State private var drag: CGFloat = 0

    private static let outline = RoundedRectangle(cornerRadius: 28, style: .continuous)
    private static let handleHeight: CGFloat = 60

    private var resting: CGFloat { shape.resting }
    private var full: CGFloat { shape.full ?? shape.resting }
    private var settledHeight: CGFloat { isExpanded ? full : resting }

    func body(content: Content) -> some View {
        let dragged = settledHeight - drag
        let height = min(max(dragged, resting), full)
        let progress = room.pageHeight > resting ? (height - resting) / (room.pageHeight - resting) : 1
        let bottom = room.cardBottom + (room.page.bottom - room.cardBottom) * progress
        content
            .environment(\.horizontalSizeClass, .compact)
            .frame(width: MapPanelRoom.width, height: height, alignment: .top)
            .overlay(alignment: .top) { if !shape.isPage { grabber } }
            .clipShape(Self.outline)
            // Glass around the content would make its forms see-through
            .background { Color.clear.glassBackground(in: Self.outline) }
            .overlay { Self.outline.strokeBorder(.separator, lineWidth: 0.5) }
            .contentShape(Self.outline)
            .gesture(PanelDrag(
                grows: !isExpanded && full > resting,
                handleBottom: room.windowHeight - bottom - height + Self.handleHeight,
                moved: { drag = $0 },
                ended: settle
            ))
            .padding(.leading, room.leading)
            .padding(.bottom, bottom)
            .offset(y: max(resting - dragged, 0))
            .animation(.snappy, value: isExpanded)
            .animation(.snappy, value: resting)
    }

    private var grabber: some View {
        Capsule()
            .fill(Color(uiColor: .systemGray2))
            .frame(width: 36, height: 5)
            .padding(.top, 5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func settle(at predictedDrag: CGFloat?) {
        withAnimation(.snappy) {
            drag = 0
            guard let predictedDrag else { return }
            switch shape.stop(at: settledHeight - predictedDrag) {
            case .closed: app.mapStore.closePanel()
            case .resting: isExpanded = false
            case .full: isExpanded = true
            case nil: break
            }
        }
    }
}
