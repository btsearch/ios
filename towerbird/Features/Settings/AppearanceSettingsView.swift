import SwiftUI

struct AppearanceSettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = self.settings

        Form {
            Section {
                HStack(alignment: .top) {
                    ForEach(AppSettings.Appearance.allCases) { appearance in
                        Spacer(minLength: 0)
                        AppearanceOption(appearance: appearance, isSelected: settings.appearance == appearance) {
                            withAnimation(.snappy) { settings.appearance = appearance }
                        }
                        Spacer(minLength: 0)
                    }
                }
                .padding(.vertical, 12)
            } footer: {
                Text("Automatic follows the appearance set for your iPhone.")
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AppearanceOption: View {
    let appearance: AppSettings.Appearance
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 10) {
                preview
                    .frame(width: 70, height: 116)
                    .clipShape(.rect(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5)
                    }
                Text(appearance.title)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color(uiColor: .tertiaryLabel))
                    .contentTransition(.symbolEffect(.replace))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected) { _, new in new }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(appearance.title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var preview: some View {
        switch appearance {
        case .light:
            MiniScreen(isDark: false)
        case .dark:
            MiniScreen(isDark: true)
        case .system:
            MiniScreen(isDark: false)
                .overlay {
                    MiniScreen(isDark: true)
                        .mask {
                            HStack(spacing: 0) {
                                Color.clear
                                Color.black
                            }
                        }
                }
        }
    }
}

private struct MiniScreen: View {
    let isDark: Bool

    var body: some View {
        let page = isDark ? Color(white: 0.08) : Color(white: 0.96)
        let card = isDark ? Color(white: 0.2) : Color.white
        let line = isDark ? Color(white: 0.38) : Color(white: 0.82)
        VStack(spacing: 6) {
            (isDark ? Color(red: 0.16, green: 0.22, blue: 0.24) : Color(red: 0.82, green: 0.91, blue: 0.88))
                .frame(height: 44)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Capsule()
                        .fill(line)
                        .frame(width: index == 1 ? 30 : 42, height: 5)
                }
            }
            .padding(7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(card, in: .rect(cornerRadius: 6, style: .continuous))
            .padding(.horizontal, 6)
            Spacer(minLength: 0)
        }
        .background(page)
    }
}
