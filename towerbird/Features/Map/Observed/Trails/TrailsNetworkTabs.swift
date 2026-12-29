import SwiftUI

struct TrailsNetworkTabs: View {
    struct Tab: Identifiable, Equatable {
        let id: Int
        let name: String
        let brand: OperatorBrand
    }

    private struct Look: Equatable {
        let tabs: [Tab]
        let isDark: Bool
        let scale: CGFloat
    }

    let tabs: [Tab]
    @Binding var selection: Int

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.imagePipeline) private var pipeline
    @State private var labels: [Int: UIImage] = [:]

    private static let markSize: CGFloat = 16

    var body: some View {
        Picker(String(localized: "Network: \(tabs.first { $0.id == selection }?.name ?? "")"), selection: $selection) {
            ForEach(tabs) { tab in
                Group {
                    if let label = labels[tab.id] {
                        Image(uiImage: label)
                    } else {
                        Text(verbatim: tab.name)
                    }
                }
                .accessibilityLabel(Text(verbatim: tab.name))
                .tag(tab.id)
            }
        }
        .glassSegmentedStyle()
        .task(id: Look(tabs: tabs, isDark: colorScheme == .dark, scale: displayScale)) {
            drawLabels()
            await withTaskGroup { group in
                for tab in tabs {
                    guard let request = OperatorBadge.logoRequest(for: tab.brand, size: Self.markSize, scale: displayScale) else { continue }
                    group.addTask { [pipeline] in _ = await pipeline.image(for: request) }
                }
            }
            guard !Task.isCancelled else { return }
            drawLabels()
        }
    }

    // A system segment shows a picture or a text, not both
    private func drawLabels() {
        var drawn: [Int: UIImage] = [:]
        for tab in tabs {
            let renderer = ImageRenderer(content: HStack(spacing: 4) {
                OperatorBadge(brand: tab.brand, size: Self.markSize)
                Text(verbatim: tab.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? .white : .black)
            }
            .environment(\.imagePipeline, pipeline)
            .environment(\.displayScale, displayScale))
            renderer.scale = displayScale
            let label = renderer.uiImage?.withRenderingMode(.alwaysOriginal)
            label?.accessibilityLabel = tab.name
            drawn[tab.id] = label
        }
        labels = drawn
    }
}
