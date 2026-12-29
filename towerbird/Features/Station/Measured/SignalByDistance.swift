import Foundation

struct SignalByDistance {
    struct Ring: Equatable {
        let fromMeters: Int
        let toMeters: Int
        let value: Double

        var middleMeters: Double { Double(fromMeters + toMeters) / 2 }

        func distance(from meters: Double) -> Double {
            max(0, Double(fromMeters) - meters, meters - Double(toMeters))
        }

        func title(units: UnitSystem) -> String {
            let (small, large) = Formatting.lengthUnits(units)
            let isShort = Formatting.converted(Double(toMeters), to: small) < 1000
            let unit = isShort ? small : large
            let digits = isShort ? 0...0 : 0...2
            let from = Formatting.converted(Double(fromMeters), to: unit).formatted(.number.precision(.fractionLength(digits)).grouping(.never))
            return "\(from)-\(Formatting.length(Formatting.converted(Double(toMeters), to: unit), unit: unit, fractionDigits: digits))"
        }
    }

    private static let tickSteps = [0.05, 0.1, 0.25, 0.5, 1, 2, 5, 10, 20, 50]
    private static let mostTickSteps = 4.0
    private static let valueMargin = 0.06

    let rings: [Ring]
    let maxMeters: Int
    let metric: CoverageMetric
    let rat: Rat

    init?(_ levels: [MeasuredCell.Geometry.Level], metric: CoverageMetric, rat: Rat) {
        rings = levels.compactMap { level in
            metric.value(of: level).map { Ring(fromMeters: level.fromMeters, toMeters: level.toMeters, value: $0) }
        }
        guard !rings.isEmpty else { return nil }
        maxMeters = levels.map(\.toMeters).reduce(rings[0].toMeters, max)
        self.metric = metric
        self.rat = rat
    }

    func ring(nearest meters: Double) -> Ring {
        rings.reduce(rings[0]) { $1.distance(from: meters) < $0.distance(from: meters) ? $1 : $0 }
    }

    var valueRange: ClosedRange<Double> {
        let values = rings.map(\.value) + metric.cuts(rat).map(Double.init)
        let lowest = values.reduce(rings[0].value, min)
        let highest = values.reduce(rings[0].value, max)
        let margin = (highest - lowest) * Self.valueMargin
        return lowest - margin...highest + margin
    }

    func ticks(units: UnitSystem) -> [Double] {
        let end = Formatting.converted(Double(maxMeters), to: Formatting.lengthUnits(units).large)
        let step = Self.tickSteps.first { end / $0 <= Self.mostTickSteps } ?? Self.tickSteps[Self.tickSteps.count - 1]
        return Array(stride(from: 0, through: end + step / 1000, by: step))
    }

    func summary(units: UnitSystem) -> String {
        let nearest = rings[0]
        let farthest = rings[rings.count - 1]
        let near = metric.text(nearest.value)
        let nearDistance = nearest.title(units: units)
        guard rings.count > 1 else { return "\(near), \(nearDistance)" }
        let far = metric.text(farthest.value)
        let farDistance = farthest.title(units: units)
        return switch metric {
        case .level: String(localized: "Signal level from \(near) at \(nearDistance) to \(far) at \(farDistance)")
        case .sinr: String(localized: "SINR from \(near) at \(nearDistance) to \(far) at \(farDistance)")
        }
    }
}

extension CoverageMetric {
    func text(_ value: Double) -> String {
        let number = Int(value.rounded()).formatted()
        return switch self {
        case .level: "\(number) dBm"
        case .sinr: "\(number) dB"
        }
    }
}
