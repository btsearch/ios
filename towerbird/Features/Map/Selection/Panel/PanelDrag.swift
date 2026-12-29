import SwiftUI
import UIKit

struct PanelDrag: UIGestureRecognizerRepresentable {
    let grows: Bool
    let handleBottom: CGFloat
    let moved: (CGFloat) -> Void
    let ended: (_ predictedDrag: CGFloat?) -> Void

    private static let coastingTime: CGFloat = 0.2

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        updateUIGestureRecognizer(pan, context: context)
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        context.coordinator.grows = grows
        context.coordinator.handleBottom = handleBottom
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let window = pan.view?.window
        let distance = pan.translation(in: window).y
        switch pan.state {
        case .began, .changed: moved(distance)
        case .ended: ended(distance + pan.velocity(in: window).y * Self.coastingTime)
        case .cancelled, .failed: ended(nil)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var grows = false
        var handleBottom: CGFloat = 0

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            grows || touch.location(in: nil).y < handleBottom || Self.isScrolledToTop(touch.view)
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            return begins(with: pan.velocity(in: pan.view?.window))
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            other is UIPanGestureRecognizer && other.view is UIScrollView
        }

        func begins(with velocity: CGPoint) -> Bool {
            abs(velocity.y) > abs(velocity.x) && (grows || velocity.y > 0)
        }

        static func isScrolledToTop(_ touched: UIView?) -> Bool {
            var view = touched
            while let current = view {
                if let scroll = current as? UIScrollView, scroll.contentOffset.y > 0.5 - scroll.adjustedContentInset.top { return false }
                view = current.superview
            }
            return true
        }
    }
}
