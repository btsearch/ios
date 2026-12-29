import SwiftUI

struct MarkerDot: View {
    let look: MarkerLook
    let isSelected: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let traits = UITraitCollection {
            $0.userInterfaceStyle = colorScheme == .dark ? .dark : .light
            $0.displayScale = displayScale
        }
        Image(uiImage: MarkerRenderer.shared.image(look.dot(isSelected: isSelected), traits: traits))
    }
}
