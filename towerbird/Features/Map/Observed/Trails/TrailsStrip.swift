import SwiftUI

struct TrailsStrip: View {
    let legend: TrailsLegend
    let isDark: Bool
    let showsScale: Bool
    let open: () -> Void
    let retry: () -> Void

    @Environment(AppModel.self) private var app
    @ScaledMetric(relativeTo: .caption2) private var scaleWidth: CGFloat = 168

    var body: some View {
        let note = legend.note
        let retries = note == .failed
        Button(action: retries ? retry : open) {
            HStack(spacing: 8) {
                OperatorBadge(brand: app.catalog.brand(forOperatorID: legend.shown.id), size: 18)
                if let note {
                    Text(verbatim: note.shortText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if retries {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(verbatim: legend.shown.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if showsScale {
                        scale
                            .padding(.leading, 6)
                    }
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 16)
            .frame(minHeight: 44)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .glassBackground(in: .capsule, interactive: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(note: note))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("Tries again."), isEnabled: retries)
    }

    @ViewBuilder
    private var scale: some View {
        if legend.isMine {
            TrailReadingSwatches(height: 8, isDark: isDark)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: scaleWidth)
        } else {
            VStack(spacing: 2) {
                TrailSwatches(height: 8, isDark: isDark)
                if let row = legend.levelRows.first {
                    TrailCutValues(rat: row[0])
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: scaleWidth)
            .accessibilityHidden(true)
        }
    }

    private func accessibilityText(note: TrailsNote?) -> String {
        let parts = [
            String(localized: legend.isMine ? "My trails" : "Trails"),
            String(localized: "Network: \(legend.shown.name)"),
            note?.shortText
        ]
        return .commaJoined(parts)
    }
}
