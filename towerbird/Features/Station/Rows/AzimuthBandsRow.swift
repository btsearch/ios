import SwiftUI

struct AzimuthBandsRow: View {
    let name: String
    let azimuth: Azimuth
    let bands: [BandLabel]
    var note: String?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: name)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Text(azimuth.title)
                    .font(azimuth == .omni ? Font.subheadline.weight(.medium) : Font.subheadline.weight(.medium).monospaced())
            }
            .frame(minWidth: 76, minHeight: 26, alignment: .leading)
            .fixedSize()

            VStack(alignment: .leading, spacing: 6) {
                chips
                if let note {
                    GapText(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var chips: some View {
        if bands.isEmpty {
            Text(verbatim: .missingValue)
                .foregroundStyle(.secondary)
                .frame(minHeight: 26)
                .accessibilityLabel("No bands")
        } else {
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(bands, id: \.self) { band in
                    BandChip(generation: band.generation, label: band.label, code: band.code)
                }
            }
        }
    }
}
