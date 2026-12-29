import SwiftUI

struct BandChip: View {
    let generation: String?
    let label: String
    var code: String?
    var isInService = true

    private static var notInService: String {
        String(localized: "not in service yet", comment: "Read after a band chip's name for a band that isn't switched on yet, e.g. 1800, not in service yet")
    }

    var body: some View {
        let text = BandText(generation: generation, label: label, code: code)
        text
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 7)
            .frame(minHeight: 26)
            .background {
                let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
                if isInService {
                    shape.fill(Color(uiColor: .tertiarySystemFill))
                } else {
                    shape.strokeBorder(Color.secondary, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String.commaJoined(text.spokenText, isInService ? nil : Self.notInService))
    }
}

struct BandText: View {
    enum Size {
        case regular, large
    }

    let generation: String?
    let label: String
    var code: String?
    var size = Size.regular

    var spokenText: String {
        [generation, label, code].compactMap { $0 }.joined(separator: " ")
    }

    var body: some View {
        HStack(alignment: size == .large ? .firstTextBaseline : .center, spacing: 5) {
            if let generation {
                GenerationBox(generation: generation, size: size == .large ? .large : .regular)
            }
            Text(verbatim: label)
                .font(size == .large ? .subheadline.weight(.semibold).monospaced() : .footnote.weight(.medium).monospaced())
            if let code {
                Text(verbatim: code)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText)
    }
}
