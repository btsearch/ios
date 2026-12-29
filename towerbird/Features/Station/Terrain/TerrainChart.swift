import Charts
import SwiftUI

struct TerrainVerdictHeader: View {
    let result: TerrainResult
    let isAbandoned: Bool

    @Environment(\.unitSystem) private var units

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title3.bold())
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var isBlocked: Bool { result.terrainVerdict == .blocked || result.surfaceVerdict == .blocked }

    private var title: String {
        if result.terrainVerdict == .blocked { return String(localized: "Blocked by terrain") }
        if result.surfaceVerdict == .blocked { return String(localized: "Blocked by buildings or vegetation") }
        return String(localized: "Clear line of sight")
    }

    private var subtitle: String {
        switch result.surfaceVerdict {
        case .pending where !isAbandoned: String(localized: "Checking buildings and vegetation…")
        case .unknown: String(localized: "No data on buildings and vegetation")
        case .pending, .clear, .blocked, .other: String(localized: "Distance \(Formatting.distance(result.distanceMeters, units: units)), azimuth \(result.bearingDegrees)°", comment: "Distance and azimuth to the receiver, e.g. Distance 1.2 km, azimuth 45°")
        }
    }

    private var symbol: String { isBlocked ? "eye.slash.circle.fill" : "eye.circle.fill" }
    private var color: Color { isBlocked ? .orange : .green }
}

struct TerrainChart: View {
    let samples: [TerrainSample]
    let units: UnitSystem
    @Binding var selectedDistance: Double?

    private var minElevation: Double {
        let lowest = samples.map { y($0.groundMeters) }.min() ?? 0
        return (lowest - 10).rounded(.down)
    }

    private var maxElevation: Double {
        let highest = samples.map { y(max($0.groundMeters, $0.surfaceMeters ?? 0, $0.sightLineMeters)) }.max() ?? y(100)
        return (highest + 10).rounded(.up)
    }

    private var selected: TerrainSample? { Self.sample(near: selectedDistance, in: samples, units: units) }

    static func sample(near distance: Double?, in samples: [TerrainSample], units: UnitSystem) -> TerrainSample? {
        guard let distance else { return nil }
        return samples.min { abs(x($0.distanceMeters, units) - distance) < abs(x($1.distanceMeters, units) - distance) }
    }

    private static func x(_ meters: Double, _ units: UnitSystem) -> Double {
        Formatting.converted(meters, to: Formatting.lengthUnits(units).large)
    }

    private func x(_ meters: Double) -> Double { Self.x(meters, units) }

    private func y(_ meters: Double) -> Double {
        Formatting.converted(meters, to: Formatting.lengthUnits(units).small)
    }

    var body: some View {
        let base = minElevation
        let top = maxElevation
        let lengthUnits = Formatting.lengthUnits(units)
        Chart {
            ForEach(samples) { sample in
                AreaMark(
                    x: .value("Distance", x(sample.distanceMeters)),
                    yStart: .value("Base", base),
                    yEnd: .value("Ground", y(sample.groundMeters))
                )
                .foregroundStyle(Color.brown.opacity(0.35))
            }
            ForEach(samples) { sample in
                if let surface = sample.surfaceMeters {
                    LineMark(x: .value("Distance", x(sample.distanceMeters)), y: .value("Surface", y(surface)), series: .value("Layer", "Surface"))
                        .foregroundStyle(Color.green.opacity(0.8))
                        .lineStyle(StrokeStyle(lineWidth: 1.2))
                }
            }
            ForEach(samples) { sample in
                LineMark(x: .value("Distance", x(sample.distanceMeters)), y: .value("Sight line", y(sample.sightLineMeters)), series: .value("Layer", "Sight line"))
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
            }
            if let selected {
                RuleMark(x: .value("Distance", x(selected.distanceMeters)))
                    .foregroundStyle(Color.secondary.opacity(0.5))
                PointMark(x: .value("Distance", x(selected.distanceMeters)), y: .value("Sight line", y(selected.sightLineMeters)))
                    .foregroundStyle(Color.accentColor)
                    .symbolSize(40)
            }
        }
        .chartYScale(domain: base...top)
        .chartXAxisLabel(alignment: .trailing) { Text(verbatim: lengthUnits.large.symbol) }
        .chartYAxisLabel { Text(verbatim: lengthUnits.small.symbol) }
        .chartXSelection(value: $selectedDistance)
        .accessibilityLabel("Terrain and line-of-sight profile")
    }
}

struct TerrainReadout: View {
    let sample: TerrainSample?

    @Environment(\.unitSystem) private var units

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let sample {
                Text(Formatting.distance(sample.distanceMeters, units: units))
                    .font(.subheadline.weight(.semibold))
                Text(verbatim: line(for: sample))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Drag across the profile", comment: "First line of the drag hint above the terrain chart")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("Shows ground, surface and sight-line heights", comment: "Second line of the drag hint above the terrain chart")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func line(for sample: TerrainSample) -> String {
        var parts = [String(localized: "Ground \(height(sample.groundMeters))", comment: "Ground elevation at the dragged point")]
        if let surface = sample.surfaceMeters {
            parts.append(String(localized: "Surface \(height(surface))", comment: "Height of buildings or vegetation at the dragged point"))
        }
        parts.append(String(localized: "Sight line \(height(sample.sightLineMeters))", comment: "Height of the line of sight at the dragged point"))
        return .commaJoined(parts)
    }

    private func height(_ meters: Double) -> String {
        Formatting.height(meters, units: units)
    }
}
