import SwiftUI
import UIKit

struct MapSnapshotBackdrop: UIViewRepresentable {
    let snapshot: UIView?

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .systemBackground
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        guard view.subviews.first !== snapshot else { return }
        view.subviews.forEach { $0.removeFromSuperview() }
        guard let snapshot else { return }
        snapshot.frame = view.bounds
        snapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(snapshot)
    }
}
