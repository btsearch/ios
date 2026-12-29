import Charts
import SwiftUI

struct SignalByDistanceView: View {
    let signal: SignalByDistance
    let isDark: Bool

    @Environment(\.unitSystem) private var units
    @State private var pickedMeters = 0.0

    var body: some View {
        let picked = signal.ring(nearest: pickedMeters)
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { readout(picked) }
                VStack(alignment: .leading, spacing: 2) { readout(picked) }
            }
            .font(.subheadline)
            .monospacedDigit()
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            SignalByDistanceChart(signal: signal, picked: picked, units: units, isDark: isDark, pickedMeters: $pickedMeters)
        }
    }

    @ViewBuilder
    private func readout(_ picked: SignalByDistance.Ring) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(signal.color(at: picked.value, isDark: isDark))
                .frame(width: 12, height: 12)
            Text(verbatim: signal.metric.text(picked.value))
                .fontWeight(.semibold)
        }
        Text(verbatim: picked.title(units: units))
            .foregroundStyle(.secondary)
    }
}

private struct SignalByDistanceChart: View {
    let signal: SignalByDistance
    let picked: SignalByDistance.Ring
    let units: UnitSystem
    let isDark: Bool
    @Binding var pickedMeters: Double

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 136
    @State private var plotWidth: CGFloat = 0

    private static let mostHeight: CGFloat = 218
    private static let lineWidth: CGFloat = 2
    private static let dotDiameters: ClosedRange<CGFloat> = 3...8
    private static let dotShareOfRing = 0.6
    private static let pickedDotGrowth: CGFloat = 4
    // A tick this close to the end has no room for a centered label
    private static let endShare = 0.9

    var body: some View {
        let cuts = signal.metric.cuts(signal.rat)
        let ticks = signal.ticks(units: units)
        let end = x(Double(signal.maxMeters))
        let levelGradient = signal.levelGradient(isDark: isDark)
        Chart {
            RuleMark(x: .value("Distance", x(picked.middleMeters)))
                .foregroundStyle(Color.secondary.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1))
                .accessibilityHidden(true)
            ForEach(signal.rings, id: \.fromMeters) { ring in
                LineMark(x: .value("Distance", x(ring.middleMeters)), y: .value("Signal", ring.value))
                    .lineStyle(StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
                    .foregroundStyle(levelGradient)
                    .accessibilityHidden(true)
            }
            .alignsMarkStylesWithPlotArea()
            ForEach(signal.rings, id: \.fromMeters) { ring in
                let diameter = dotDiameter(of: ring)
                PointMark(x: .value("Distance", x(ring.middleMeters)), y: .value("Signal", ring.value))
                    .symbolSize(CGSize(width: diameter, height: diameter))
                    .foregroundStyle(signal.color(at: ring.value, isDark: isDark))
                    .accessibilityHidden(true)
            }
        }
        .chartXScale(domain: 0...end)
        .chartYScale(domain: signal.valueRange)
        .chartXAxis {
            AxisMarks(values: ticks) { tick in
                AxisValueLabel(anchor: anchor(of: ticks[tick.index], end: end)) {
                    Text(verbatim: label(at: tick.index, in: ticks))
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: cuts) { cut in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                if !dynamicTypeSize.isAccessibilitySize || cut.index.isMultiple(of: 2) {
                    AxisValueLabel {
                        Text(verbatim: cuts[cut.index].formatted())
                    }
                }
            }
        }
        .chartPlotStyle { plot in
            plot.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plotWidth = $0 }
        }
        .chartXSelection(value: Binding(get: { nil }, set: pick))
        .frame(height: min(height, Self.mostHeight))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(signal.summary(units: units))
        .accessibilityAddTraits(.isImage)
    }

    private var unit: UnitLength { Formatting.lengthUnits(units).large }

    private func x(_ meters: Double) -> Double {
        Formatting.converted(meters, to: unit)
    }

    private func dotDiameter(of ring: SignalByDistance.Ring) -> CGFloat {
        let ringWidth = plotWidth * Double(ring.toMeters - ring.fromMeters) / Double(max(signal.maxMeters, 1))
        let range = Self.dotDiameters
        let diameter = min(max(ringWidth * Self.dotShareOfRing, range.lowerBound), range.upperBound)
        return ring == picked ? diameter + Self.pickedDotGrowth : diameter
    }

    private func pick(_ distance: Double?) {
        guard let distance else { return }
        pickedMeters = Measurement(value: distance, unit: unit).converted(to: .meters).value
    }

    private func label(at index: Int, in ticks: [Double]) -> String {
        guard index == ticks.count - 1 else { return ticks[index].formatted() }
        return Formatting.length(ticks[index], unit: unit, fractionDigits: 0...2)
    }

    private func anchor(of tick: Double, end: Double) -> UnitPoint {
        if tick == 0 { return .topLeading }
        return tick > end * Self.endShare ? .topTrailing : .top
    }
}

private extension SignalByDistance {
    func levelGradient(isDark: Bool) -> LinearGradient {
        let range = valueRange
        let cuts = metric.cuts(rat).map(Double.init)
        let edges = [range.lowerBound] + cuts + [range.upperBound]
        let stops = zip(edges, edges.dropFirst()).flatMap { low, high in
            let color = color(at: (low + high) / 2, isDark: isDark)
            return [low, high].map { Gradient.Stop(color: color, location: ($0 - range.lowerBound) / (range.upperBound - range.lowerBound)) }
        }
        return LinearGradient(stops: stops, startPoint: .bottom, endPoint: .top)
    }

    func color(at value: Double, isDark: Bool) -> Color {
        Color(uiColor: UIColor(hex: metric.color(of: value, rat: rat, isDark: isDark)))
    }
}
