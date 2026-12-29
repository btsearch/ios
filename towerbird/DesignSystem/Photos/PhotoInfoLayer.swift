import SwiftUI

@Observable
final class InfoTransition {
    var photo: CGFloat = 0
    var panel: CGFloat = 0

    func track(_ progress: CGFloat) {
        photo = progress
        panel = progress
    }
}

struct PhotoInfoLayer: View {
    let item: PhotoViewer.Item
    let stationLine: PhotoStationLine?
    let aspectRatio: CGFloat
    let page: CGRect
    let controlsTop: CGFloat
    let transition: InfoTransition
    @Binding var scrollPosition: ScrollPosition
    let close: () -> Void
    let onPhotoDrag: (CGFloat) -> Void
    let onPhotoDragEnd: (CGFloat, _ predicted: CGFloat) -> Void

    static let photoBottomShare: CGFloat = 0.46
    private static let gap: CGFloat = 16
    private static let panelRise: CGFloat = 0.25

    var body: some View {
        GeometryReader { proxy in
            let frame = proxy.frame(in: .global)
            let size = proxy.size
            let pageArea = page.height > 0 ? CGRect(x: 0, y: page.minY - frame.minY, width: size.width, height: page.height) : CGRect(origin: .zero, size: size)
            let openHeight = aspectRatio > 0 ? size.width / aspectRatio : 0
            let openBottom = min(openHeight, size.height * Self.photoBottomShare)
            let panelTop = openBottom + Self.gap
            let closedPhoto = fitted(in: pageArea)
            let openPhoto = CGRect(x: 0, y: openBottom - openHeight, width: size.width, height: openHeight)
            ZStack(alignment: .topLeading) {
                InfoDriven(transition: transition, value: \.panel, effect: { PanelMotion(progress: $0, hiddenY: panelTop + size.height * Self.panelRise, shownY: panelTop) }) {
                    PhotoInfoPage(item: item, stationLine: stationLine, bottomInset: max(frame.maxY - controlsTop, 0), position: $scrollPosition, close: close)
                        .frame(width: size.width, height: max(size.height - panelTop, 0))
                }
                InfoDriven(transition: transition, value: \.photo, effect: { PhotoMotion(progress: $0, closed: closedPhoto, open: openPhoto) }) {
                    RemoteImage(url: item.url, pointSize: ZoomablePhoto.pointSize, contentMode: .fill)
                        .frame(width: size.width, height: openHeight)
                        .clipped()
                        .contentShape(.rect)
                        .onTapGesture(perform: close)
                        .gesture(
                            DragGesture(minimumDistance: 8)
                                .onChanged { onPhotoDrag($0.translation.height) }
                                .onEnded { onPhotoDragEnd($0.translation.height, $0.predictedEndTranslation.height) }
                        )
                }
                .accessibilityHidden(true)
            }
        }
    }

    private func fitted(in area: CGRect) -> CGRect {
        guard area.width > 0, area.height > 0, aspectRatio > 0 else { return area }
        let size = area.width / area.height > aspectRatio
            ? CGSize(width: area.height * aspectRatio, height: area.height)
            : CGSize(width: area.width, height: area.width / aspectRatio)
        return CGRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height)
    }
}

@Animatable
private struct PhotoMotion: GeometryEffect {
    var progress: CGFloat
    @AnimatableIgnored var closed: CGRect
    @AnimatableIgnored var open: CGRect

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard open.width > 0, open.height > 0 else { return ProjectionTransform() }
        let width = mix(closed.width, open.width)
        let height = mix(closed.height, open.height)
        return ProjectionTransform(CGAffineTransform(a: width / open.width, b: 0, c: 0, d: height / open.height, tx: mix(closed.minX, open.minX), ty: mix(closed.minY, open.minY)))
    }

    private func mix(_ from: CGFloat, _ to: CGFloat) -> CGFloat {
        from + (to - from) * progress
    }
}

struct InfoDriven<Content: View, Effect: ViewModifier>: View {
    let transition: InfoTransition
    let value: KeyPath<InfoTransition, CGFloat>
    let effect: (CGFloat) -> Effect
    @ViewBuilder let content: Content

    var body: some View {
        content.modifier(effect(transition[keyPath: value]))
    }
}

@Animatable
struct InfoFade: ViewModifier {
    var progress: CGFloat

    func body(content: Content) -> some View {
        content.opacity(max(1 - progress * 2.5, 0))
    }
}

@Animatable
private struct PanelMotion: ViewModifier {
    var progress: CGFloat
    @AnimatableIgnored var hiddenY: CGFloat
    @AnimatableIgnored var shownY: CGFloat

    func body(content: Content) -> some View {
        content
            .offset(y: hiddenY + (shownY - hiddenY) * progress)
            .opacity(progress)
    }
}
