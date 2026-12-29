import SwiftUI

struct CoverageCellLegend: View {
    let cell: MeasuredCell
    let metric: CoverageMetric
    let isZoomedOut: Bool
    let isDark: Bool
    let pick: (CoverageMetric) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                title
                    .font(.subheadline)
                Spacer(minLength: 0)
                MetricPicker(rat: cell.rat, metric: metric, pick: pick)
            }
            .frame(minHeight: 32)
            VStack(spacing: 4) {
                TrailSwatches(height: 12, isDark: isDark)
                TrailCutValues(metric: metric, rat: cell.rat)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 8)
            VStack(alignment: .leading, spacing: 6) {
                if isZoomedOut { Text(ShownCoverage.Note.zoomedOut.text) }
                switch metric {
                case .level: Text("The color shows this cell's signal level wherever it was measured, even where another cell served the phone.")
                case .sinr: Text("SINR at the time of measurement. It changes with network load.")
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
            let edges = shownEdges
            if !edges.isEmpty {
                CoverageEdges(edges: edges, isDark: isDark)
                    .padding(.top, 16)
            }
        }
        .padding(.horizontal, 20)
    }

    private var title: Text {
        switch metric {
        case .level: Text("\(Text("Signal").fontWeight(.semibold)) \(Text(verbatim: "(dBm)").foregroundStyle(.secondary))")
        case .sinr: Text("\(Text(verbatim: "SINR").fontWeight(.semibold)) \(Text(verbatim: "(dB)").foregroundStyle(.secondary))")
        }
    }

    private var shownEdges: [MeasuredCell.Edge] {
        MeasuredCell.Edge.Kind.known.flatMap { kind in (cell.edges ?? []).filter { $0.kind == kind } }
    }
}

private struct CoverageEdges: View {
    let edges: [MeasuredCell.Edge]
    let isDark: Bool

    @Environment(\.unitSystem) private var units

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Where the coverage ends")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(edges.enumerated()), id: \.offset) { _, edge in
                HStack(spacing: 12) {
                    CoverageEdgeSample(kind: edge.kind, isDark: isDark)
                    Text(edge.kind.title)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Text(verbatim: Formatting.distance(Double(edge.lengthMeters), units: units))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct CoverageEdgeSample: View {
    let kind: MeasuredCell.Edge.Kind
    let isDark: Bool

    var body: some View {
        let isThin = kind == .unmeasured
        let width = isThin ? 1 : 1.75
        let dashes = kind.dashPattern ?? []
        Path { path in
            path.move(to: CGPoint(x: width, y: 5))
            path.addLine(to: CGPoint(x: 28 - width, y: 5))
        }
        .stroke(
            Color(uiColor: UIColor(hex: CoveragePalette.outline(isDark: isDark))).opacity(isThin ? 0.7 : 1),
            style: StrokeStyle(lineWidth: width, lineCap: dashes.isEmpty ? .butt : .round, dash: dashes.map { CGFloat($0 * width) })
        )
        .frame(width: 28, height: 10)
        .accessibilityHidden(true)
    }
}

private extension MeasuredCell.Edge.Kind {
    var title: LocalizedStringKey {
        switch self {
        case .handedOver: "Another cell takes over"
        case .faded: "The signal fades"
        case .otherLayer: "The network moves phones to another band"
        case .unmeasured, .other: "Nobody measured further"
        }
    }
}
