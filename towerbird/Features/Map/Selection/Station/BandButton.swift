import SwiftUI

struct BandButton<Label: View>: View {
    let isSelected: Bool
    let select: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button(action: select) {
            label()
                .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.primary))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .tint(isSelected ? Color.accentColor : Color.gray)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
