import SwiftUI

struct NetworkPicker: View {
    let tabs: [TrailsNetworkTabs.Tab]
    @Binding var selection: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let maxTabs = 4

    var body: some View {
        if tabs.count > Self.maxTabs || dynamicTypeSize.isAccessibilitySize {
            menu
        } else {
            TrailsNetworkTabs(tabs: tabs, selection: $selection)
        }
    }

    @ViewBuilder
    private var menu: some View {
        if let shown = tabs.first(where: { $0.id == selection }) {
            let title = String(localized: "Network: \(shown.name)")
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(tabs) { tab in
                        Text(verbatim: tab.name).tag(tab.id)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 12) {
                    OperatorBadge(brand: shown.brand, size: 20)
                    Text(verbatim: shown.name)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .filledRow()
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
        }
    }
}
