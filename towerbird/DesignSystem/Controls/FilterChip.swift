import SwiftUI

struct FilterChip<Leading: View>: View {
    let title: Text
    let isOn: Bool
    let action: () -> Void
    let leading: Leading

    init(_ title: LocalizedStringKey, isOn: Bool, action: @escaping () -> Void, @ViewBuilder leading: () -> Leading) {
        self.init(title: Text(title), isOn: isOn, action: action, leading: leading)
    }

    private init(title: Text, isOn: Bool, action: @escaping () -> Void, leading: () -> Leading) {
        self.title = title
        self.isOn = isOn
        self.action = action
        self.leading = leading()
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                leading
                title
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .foregroundStyle(isOn ? Color.white : Color.primary)
            .background(isOn ? Color.accentColor : Color(uiColor: .tertiarySystemFill), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

extension FilterChip where Leading == EmptyView {
    init(_ title: LocalizedStringKey, isOn: Bool, action: @escaping () -> Void) {
        self.init(title: Text(title), isOn: isOn, action: action, leading: { EmptyView() })
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ title: S, isOn: Bool, action: @escaping () -> Void) {
        self.init(title: Text(title), isOn: isOn, action: action, leading: { EmptyView() })
    }
}
