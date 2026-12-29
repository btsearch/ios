import SwiftUI

// Fixed colors, because `.primary` in a list button resolves to the tint
struct SelectableRow<Label: View>: View {
    let isSelected: Bool
    let action: () -> Void
    let label: Label

    init(isSelected: Bool, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.isSelected = isSelected
        self.action = action
        self.label = label()
    }

    init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self.init(isSelected: isOn.wrappedValue, action: { isOn.wrappedValue.toggle() }, label: label)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                label
                    .foregroundStyle(Color.primary)
                Spacer(minLength: 8)
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected)
    }
}
