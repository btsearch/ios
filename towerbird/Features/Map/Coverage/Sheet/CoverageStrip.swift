import SwiftUI

struct CoverageStrip: View {
    let coverage: ShownCoverage
    let isDark: Bool
    let open: () -> Void
    let retry: () -> Void
    let close: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption2) private var scaleWidth: CGFloat = 158

    private enum LegendDetail {
        case full, short, hidden
    }

    private static let maxWidth: CGFloat = 370
    private static let swatchesWidth: CGFloat = 96

    var body: some View {
        // Around the whole row, because a rounded width inside it drops the legend
        ViewThatFits(in: .horizontal) {
            row(.full)
            row(.short)
            row(.hidden)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassBackground(in: .capsule, interactive: true)
        .frame(maxWidth: Self.maxWidth, alignment: .leading)
    }

    private func row(_ detail: LegendDetail) -> some View {
        let note = coverage.note
        let retries = note == .failed
        return HStack(spacing: 0) {
            Button(action: retries ? retry : open) {
                HStack(spacing: 8) {
                    if let station = coverage.station {
                        OperatorBadge(brand: station.brand, size: 18)
                    }
                    if let note {
                        noteText(note)
                    } else if let station = coverage.station, let ready = coverage.ready {
                        names(ready.cell?.shortName ?? station.displayID, band: ready.band.name)
                        legend(ready, detail: detail)
                            .padding(.leading, 6)
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 6)
                .padding(.vertical, 6)
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(Text("Tries again."), isEnabled: retries)

            Button(action: close) {
                Image(systemName: "xmark.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Turn off measured coverage")
        }
    }

    @ViewBuilder
    private func noteText(_ note: ShownCoverage.Note) -> some View {
        if note == .loading {
            ProgressView()
                .controlSize(.small)
        }
        Text(note.text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        if note == .failed {
            Image(systemName: "arrow.clockwise")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private func names(_ name: String, band: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: name)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
            Text(verbatim: band)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private func legend(_ ready: ShownCoverage.Ready, detail: LegendDetail) -> some View {
        switch (ready.legend, detail) {
        case (_, .hidden): EmptyView()
        case let (.directions(cells), .full): directions(cells)
        case (.directions, .short): count(ready.band.cells.count)
        case let (.count(cells), _): count(cells)
        case let (.scale(metric, rat), _): scale(metric, rat: rat)
        }
    }

    private func directions(_ cells: [CoverageCell]) -> some View {
        HStack(spacing: 12) {
            ForEach(cells) { cell in
                HStack(spacing: 4) {
                    CoverageSquare(colorIndex: cell.colorIndex, side: 10, isDark: isDark)
                    Text(verbatim: cell.shortName)
                        .font(.footnote.weight(.medium))
                        .monospacedDigit()
                        .fixedSize()
                }
            }
        }
    }

    private func count(_ cells: Int) -> some View {
        Text("\(cells) cells")
            .font(.footnote.weight(.medium))
            .lineLimit(1)
    }

    @ViewBuilder
    private func scale(_ metric: CoverageMetric, rat: Rat) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            TrailSwatches(height: 8, isDark: isDark)
                .frame(width: Self.swatchesWidth)
        } else {
            VStack(spacing: 2) {
                TrailSwatches(height: 8, isDark: isDark)
                TrailCutValues(metric: metric, rat: rat)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(width: scaleWidth)
        }
    }

    private func legendText(_ ready: ShownCoverage.Ready) -> String {
        ready.cell == nil ? String(localized: "\(ready.band.cells.count) cells") : ready.metric.name
    }

    private var accessibilityText: String {
        let parts = [
            String(localized: "Measured coverage"),
            coverage.station?.title,
            coverage.ready?.cell?.name,
            coverage.ready?.band.name,
            coverage.note.map { String(localized: $0.text) } ?? coverage.ready.map(legendText),
        ]
        return .commaJoined(parts)
    }
}
