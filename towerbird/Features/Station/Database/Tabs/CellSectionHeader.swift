import SwiftUI

struct CellSectionHeader<Networks: View>: View {
    let rat: Rat
    let count: Int
    let sharedLine: String
    @ViewBuilder let networks: () -> Networks

    @ScaledMetric(relativeTo: .title2) private var capHeight: CGFloat = 15.5

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer()
                    cellCount
                }
                VStack(alignment: .leading, spacing: 2) {
                    title
                    cellCount
                }
            }
            if !sharedLine.isEmpty {
                GapText(sharedLine)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            networks()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let generation = rat.generation {
                GenerationBox(generation: generation, size: .heading)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + capHeight / 2 }
            }
            Text(verbatim: rat.name)
                .font(.title2.bold())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rat.title)
        .accessibilityAddTraits(.isHeader)
    }

    private var cellCount: some View {
        Text("\(count) cells")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}
