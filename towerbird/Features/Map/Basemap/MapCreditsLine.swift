import SwiftUI

struct MapCreditsLine: View {
    let credit: MapCredit
    let isDark: Bool
    var showsLine = true

    @State private var collapsedLine: String?

    // OpenStreetMap lets the credit hide behind an icon once it was shown
    private static let shownFor = Duration.seconds(5)

    var body: some View {
        let isCollapsed = !showsLine || collapsedLine == credit.line
        let tint = isDark ? Color.white.opacity(0.6) : Color.black.opacity(0.6)
        Menu {
            ForEach(credit.entries + [MapCredits.btsearch], id: \.self) { entry in
                Link(destination: entry.url) {
                    Text(verbatim: entry.title)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "info.circle")
                    .font(isCollapsed ? .footnote : .caption2)
                if !isCollapsed {
                    Text(verbatim: credit.line)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .transition(.opacity)
                }
            }
            .font(.caption2)
            .foregroundStyle(tint)
            .shadow(color: isDark ? .black.opacity(0.6) : .white.opacity(0.8), radius: 2)
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .contentShape(.rect.inset(by: -10))
        }
        .menuOrder(.fixed)
        .task(id: credit.line) {
            guard showsLine, collapsedLine != credit.line else { return }
            try? await Task.sleep(for: Self.shownFor)
            guard !Task.isCancelled else { return }
            withAnimation(.snappy) { collapsedLine = credit.line }
        }
        .accessibilityLabel(Text("Map credits"))
        .accessibilityValue(Text(verbatim: credit.line))
    }
}
