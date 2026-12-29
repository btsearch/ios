import SwiftUI

// SwiftUI makes all segments equally wide, which doesn't fit in Polish
struct AppearanceSegments: UIViewRepresentable {
    @Binding var selection: AppSettings.Appearance

    private static let options = AppSettings.Appearance.allCases

    func makeUIView(context: Context) -> UISegmentedControl {
        let selection = $selection
        let control = UISegmentedControl(frame: .zero, actions: Self.options.map { option in
            UIAction(title: option.title) { _ in selection.wrappedValue = option }
        })
        control.apportionsSegmentWidthsByContent = true
        control.accessibilityContainerType = .semanticGroup
        control.accessibilityLabel = String(localized: "Variant")
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        let index = Self.options.firstIndex(of: selection) ?? UISegmentedControl.noSegment
        if control.selectedSegmentIndex != index { control.selectedSegmentIndex = index }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView control: UISegmentedControl, context: Context) -> CGSize? {
        let size = control.intrinsicContentSize
        return CGSize(width: min(size.width, proposal.width ?? size.width), height: size.height)
    }
}
