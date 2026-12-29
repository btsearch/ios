import SwiftUI
import UIKit

struct ZoomablePhoto: View {
    let url: URL?
    let isCurrent: Bool
    let onTap: () -> Void
    let onZoomChange: (Bool) -> Void

    @Environment(\.displayScale) private var displayScale

    static let pointSize: CGFloat = 900

    var body: some View {
        PipelineImage(request: url.map { .photo($0, maxPixelSize: Self.pointSize * displayScale) }, animation: .easeOut(duration: 0.2)) { phase in
            ZStack {
                if case let .loaded(image) = phase {
                    ZoomingImageView(image: image, isCurrent: isCurrent, onTap: onTap, onZoomChange: onZoomChange)
                        .transition(.opacity)
                } else {
                    Group {
                        if case .loading = phase {
                            ProgressView()
                        } else {
                            Image(systemName: "photo")
                                .font(.title2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(.rect)
                    .onTapGesture(perform: onTap)
                }
            }
        }
    }
}

private struct ZoomingImageView: UIViewRepresentable {
    let image: UIImage
    let isCurrent: Bool
    let onTap: () -> Void
    let onZoomChange: (Bool) -> Void

    func makeUIView(context: Context) -> ZoomingScrollView {
        let view = ZoomingScrollView()
        view.onZoomChange = onZoomChange
        view.onTap = onTap
        view.display(image)
        return view
    }

    func updateUIView(_ view: ZoomingScrollView, context: Context) {
        view.onZoomChange = onZoomChange
        view.onTap = onTap
        if view.image !== image { view.display(image) }
        if !isCurrent { view.resetZoom() }
    }
}

private final class ZoomingScrollView: UIScrollView, UIScrollViewDelegate {
    var onTap: (() -> Void)?
    var onZoomChange: ((Bool) -> Void)?
    private(set) var image: UIImage?

    private let imageView = UIImageView()
    private var fittedSize: CGSize = .zero
    private var wasZoomed = false

    private static let maximumZoom: CGFloat = 4
    private static let doubleTapZoom: CGFloat = 2.5

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        decelerationRate = .fast
        contentInsetAdjustmentBehavior = .never
        bouncesZoom = true
        minimumZoomScale = 1
        maximumZoomScale = Self.maximumZoom
        backgroundColor = .clear
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = false
        addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.require(toFail: doubleTap)
        addGestureRecognizer(tap)
        updateScrolling()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func display(_ image: UIImage) {
        self.image = image
        imageView.image = image
        fitImage()
    }

    func resetZoom() {
        guard zoomScale != minimumZoomScale else { return }
        setZoomScale(minimumZoomScale, animated: false)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if fittedSize != fitSize(for: bounds.size) { fitImage() }
        centerImage()
    }

    private func fitSize(for bounds: CGSize) -> CGSize {
        guard let image, image.size.width > 0, image.size.height > 0, bounds.width > 0, bounds.height > 0 else { return .zero }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        return CGSize(width: image.size.width * scale, height: image.size.height * scale)
    }

    private func fitImage() {
        let size = fitSize(for: bounds.size)
        fittedSize = size
        zoomScale = 1
        imageView.frame = CGRect(origin: .zero, size: size)
        contentSize = size
        centerImage()
        updateScrolling()
    }

    private func centerImage() {
        let horizontal = max((bounds.width - contentSize.width) / 2, 0)
        let vertical = max((bounds.height - contentSize.height) / 2, 0)
        contentInset = UIEdgeInsets(top: vertical, left: horizontal, bottom: vertical, right: horizontal)
    }

    private var isZoomedIn: Bool { zoomScale > minimumZoomScale + 0.01 }

    private func updateScrolling() {
        let isZoomed = isZoomedIn
        isScrollEnabled = isZoomed
        guard isZoomed != wasZoomed else { return }
        wasZoomed = isZoomed
        // A reset can come from a SwiftUI update, so state has to change after it
        DispatchQueue.main.async { [onZoomChange] in onZoomChange?(isZoomed) }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerImage()
        updateScrolling()
    }

    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        updateScrolling()
    }

    @objc private func handleTap() {
        onTap?()
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if isZoomedIn {
            setZoomScale(minimumZoomScale, animated: true)
            return
        }
        let point = gesture.location(in: imageView)
        let size = CGSize(width: bounds.width / Self.doubleTapZoom, height: bounds.height / Self.doubleTapZoom)
        zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height), animated: true)
    }
}
