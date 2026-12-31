import Observation
import SwiftUI

enum WindowLayout: Equatable, Sendable {
    case narrow, wide
}

struct WindowShape: Equatable, Sendable {
    private static let smallestWide = CGSize(width: 640, height: 500)

    var size: CGSize?
    var hasRegularClasses = false

    var layoutByClass: WindowLayout { hasRegularClasses ? .wide : .narrow }

    var layoutBySize: WindowLayout? {
        size.map { $0.width >= Self.smallestWide.width && $0.height >= Self.smallestWide.height ? .wide : .narrow }
    }

    // While a Duo folds, the size classes change a moment before the size
    var isHalfChanged: Bool { layoutBySize.map { $0 != layoutByClass } ?? false }
}

@MainActor
@Observable
final class WindowLayoutKeeper {
    private static let narrowestBars: CGFloat = 44

    private(set) var layout = WindowLayout.narrow
    private(set) var isShort = false
    private(set) var width: CGFloat = 0
    private(set) var barsEdge: HorizontalEdge?
    private(set) var islandEdge: HorizontalEdge?
    private(set) var fold: CGRect?
    private(set) var camera: CGRect?

    var hasBarsOnTop: Bool { layout == .narrow && barsEdge == nil }

    @ObservationIgnored private var shape = WindowShape()
    @ObservationIgnored private var settling: Task<Void, Never>?
    @ObservationIgnored private let settleDelay: Duration

    init(settleDelay: Duration = .milliseconds(400)) {
        self.settleDelay = settleDelay
    }

    func sizeDidChange(to size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        shape.size = size
        if size.width != width { width = size.width }
        shapeDidChange()
    }

    func classesDidChange(isRegular: Bool) {
        shape.hasRegularClasses = isRegular
        shapeDidChange()
    }

    func heightDidChange(isShort: Bool) {
        if isShort != self.isShort { self.isShort = isShort }
    }

    // `toolbarVerticalEdge` can stay nil after a Duo unfolds, its safe area is always right
    func safeAreaDidChange(leading: CGFloat, trailing: CGFloat) {
        let edge: HorizontalEdge? = abs(trailing - leading) < Self.narrowestBars ? nil : trailing > leading ? .trailing : .leading
        if edge != barsEdge { barsEdge = edge }
    }

    func interfaceDidTurn(to orientation: UIInterfaceOrientation) {
        let edge: HorizontalEdge? = switch orientation {
        case .landscapeLeft: .trailing
        case .landscapeRight: .leading
        default: nil
        }
        if edge != islandEdge { islandEdge = edge }
    }

    func foldDidChange(to frame: CGRect?) {
        if frame != fold { fold = frame }
    }

    func cameraDidChange(to frame: CGRect?) {
        if frame != camera { camera = frame }
    }

    private func shapeDidChange() {
        settling?.cancel()
        settling = nil
        guard shape.isHalfChanged else {
            follow(shape.layoutByClass)
            return
        }
        settling = Task { [weak self, settleDelay] in
            try? await Task.sleep(for: settleDelay)
            guard !Task.isCancelled, let self else { return }
            follow(shape.layoutByClass)
        }
    }

    private func follow(_ next: WindowLayout) {
        if next != layout { layout = next }
    }
}

extension View {
    func tracksWindowLayout(in keeper: WindowLayoutKeeper) -> some View {
        modifier(WindowLayoutTracking(keeper: keeper))
    }
}

@available(iOS 27.1, *)
private struct ReservedRegionsReader: View {
    let keeper: WindowLayoutKeeper

    var body: some View {
        GeometryReader { window in
            Color.clear
                .onChange(of: window.reservedRegions(kind: .division).first?.frame, initial: true) { _, frame in
                    keeper.foldDidChange(to: frame)
                }
                .onChange(of: camera(in: window), initial: true) { _, frame in keeper.cameraDidChange(to: frame) }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // The clock's region starts at the edge of the screen, a camera never does
    private func camera(in window: GeometryProxy) -> CGRect? {
        window.reservedRegions(kind: .occlusion).map(\.frame).first { $0.minX > 0 && $0.minY > 0 }
    }
}

private struct WindowLayoutTracking: ViewModifier {
    let keeper: WindowLayoutKeeper

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    func body(content: Content) -> some View {
        content
            .onChange(of: horizontalSizeClass == .regular && verticalSizeClass == .regular, initial: true) { _, isRegular in
                keeper.classesDidChange(isRegular: isRegular)
            }
            .onChange(of: verticalSizeClass == .compact, initial: true) { _, isShort in
                keeper.heightDidChange(isShort: isShort)
            }
            .onGeometryChange(for: CGSize.self) { geometry in
                let safeArea = geometry.safeAreaInsets
                return CGSize(
                    width: geometry.size.width + safeArea.leading + safeArea.trailing,
                    height: geometry.size.height + safeArea.top + safeArea.bottom
                )
            } action: { keeper.sizeDidChange(to: $0) }
            .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { keeper.safeAreaDidChange(leading: $0.leading, trailing: $0.trailing) }
            .background { InterfaceOrientationReader { keeper.interfaceDidTurn(to: $0) } }
            .background { if #available(iOS 27.1, *) { ReservedRegionsReader(keeper: keeper) } }
    }
}

// Turning from one landscape side to the other changes no size, size class or safe area
private struct InterfaceOrientationReader: UIViewRepresentable {
    let didTurn: @MainActor (UIInterfaceOrientation) -> Void

    func makeUIView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.isUserInteractionEnabled = false
        view.didTurn = didTurn
        return view
    }

    func updateUIView(_ view: ReaderView, context: Context) {}

    final class ReaderView: UIView {
        var didTurn: (@MainActor (UIInterfaceOrientation) -> Void)?
        private var observation: NSKeyValueObservation?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            observation = window?.windowScene?.observe(\.effectiveGeometry, options: .initial) { [weak self] scene, _ in
                Task { @MainActor in self?.didTurn?(scene.effectiveGeometry.interfaceOrientation) }
            }
        }
    }
}
