import SwiftUI

extension EnvironmentValues {
    @Entry var isOnRaisedPage = false
}

extension View {
    func raisedPage(_ isOn: Bool = true) -> some View {
        environment(\.isOnRaisedPage, isOn)
            .background { if isOn { Color.raised(.systemGroupedBackground).ignoresSafeArea() } }
    }
}

extension Color {
    static func raised(_ color: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            color.resolvedColor(with: traits.modifyingTraits { $0.userInterfaceLevel = .elevated })
        })
    }
}

// Sheets use the elevated colours by themselves, a NavigationStack outside one has to be told
struct RaisedNavigation: UIViewRepresentable {
    func makeUIView(context: Context) -> RaisingView {
        let view = RaisingView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: RaisingView, context: Context) {}

    final class RaisingView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            var responder = next
            while let current = responder, !(current is UINavigationController) { responder = current.next }
            (responder as? UINavigationController)?.traitOverrides.userInterfaceLevel = .elevated
        }
    }
}
