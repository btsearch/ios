import SwiftUI

struct GenerationBox: View {
    enum Size {
        case regular, large, heading
    }

    let generation: String
    let size: Size

    var body: some View {
        Text(verbatim: generation)
            .font(font)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .padding(.horizontal, size == .heading ? 5 : 4)
            .padding(.vertical, size == .heading ? 2 : 1)
            .background(background, in: .rect(cornerRadius: size == .heading ? 5 : 4, style: .continuous))
    }

    private var font: Font {
        switch size {
        case .regular: .system(size: 10, weight: .semibold, design: .monospaced)
        case .large: .caption2.weight(.semibold).monospaced()
        case .heading: .footnote.weight(.semibold).monospaced()
        }
    }

    private var background: AnyShapeStyle {
        size == .large ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Color.primary.opacity(0.08))
    }
}
