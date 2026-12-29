import SwiftUI

struct ExpandableText: View {
    private let text: Text
    private let collapsedLines: Int
    private let buttonFont: Font
    private let onExpand: () -> Void

    @State private var isExpanded = false
    @State private var fullHeight: CGFloat = 0
    @State private var collapsedHeight: CGFloat = 0

    init(_ text: Text, collapsedLines: Int, buttonFont: Font = .footnote.weight(.semibold), onExpand: @escaping () -> Void = {}) {
        self.text = text
        self.collapsedLines = collapsedLines
        self.buttonFont = buttonFont
        self.onExpand = onExpand
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            text
                .lineLimit(isExpanded ? nil : collapsedLines)
                .background {
                    ZStack {
                        measured(lineLimit: nil) { fullHeight = $0 }
                        measured(lineLimit: collapsedLines) { collapsedHeight = $0 }
                    }
                    .hidden()
                }
            if fullHeight > collapsedHeight + 1 {
                Button(isExpanded ? "Show Less" : "Show More") {
                    withAnimation(.snappy) { isExpanded.toggle() }
                    if isExpanded { onExpand() }
                }
                .font(buttonFont)
                .buttonStyle(.borderless)
            }
        }
    }

    private func measured(lineLimit: Int?, onHeight: @escaping (CGFloat) -> Void) -> some View {
        text
            .lineLimit(lineLimit)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeight($0) }
    }
}
