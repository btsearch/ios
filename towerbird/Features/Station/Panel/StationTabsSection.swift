import SwiftUI

enum StationTabsAnchor: Hashable {
    case tabs
}

struct StationTabsSection<Tab: Hashable, Content: View>: View {
    let tabs: [Tab]
    @Binding var selection: Tab
    let title: (Tab) -> String
    let metrics: StationPanelMetrics
    let proxy: ScrollViewProxy
    var load: (Tab) async -> Void = { _ in }
    @ViewBuilder let content: () -> Content

    @State private var isPinned = false
    @State private var pickerHeight: CGFloat = 0

    var body: some View {
        let barHeight = metrics.barHeight
        Color.clear
            .frame(height: 0)
            .id(StationTabsAnchor.tabs)
            .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY <= barHeight + 1 } action: { isPinned = $0 }

        Section {
            content()
                .padding(.top, 14)
                .padding(.bottom, 32)
                // Tall enough to always scroll to the pinned tabs
                .frame(minHeight: max(metrics.visibleHeight - pickerHeight, 0), alignment: .top)
                // Animating the tab swap would keep the old tab's layout, so only the picker animates
                .transaction(value: selection) { $0.animation = nil }
        } header: {
            Picker("Section", selection: $selection.animation(.snappy(duration: 0.25))) {
                ForEach(tabs, id: \.self) { tab in
                    Text(title(tab)).tag(tab)
                }
            }
            .glassSegmentedStyle()
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pickerHeight = $0 }
            .task(id: selection) { await load(selection) }
            .onChange(of: tabs, initial: true) { _, available in
                if !available.contains(selection), let first = available.first { selection = first }
            }
            // In the same update, scrolling still measures the old tab
            .onChange(of: selection) {
                guard isPinned else { return }
                Task { @MainActor in
                    withTransaction(\.disablesAnimations, true) { proxy.scrollTo(StationTabsAnchor.tabs, anchor: .top) }
                }
            }
        }
    }
}
