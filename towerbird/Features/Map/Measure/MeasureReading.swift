import CoreLocation
import Foundation

struct MeasureReading {
    let reference: CLLocationCoordinate2D
    let target: CLLocationCoordinate2D

    var meters: Double { Geodesy.distance(reference, target) }

    func distanceText(units: UnitSystem) -> String { Formatting.preciseDistance(meters, units: units) }

    var azimuthText: String { String(localized: "\(Directions.wholeDegrees(Geodesy.bearing(from: reference, to: target)))°") }

    func spokenText(units: UnitSystem) -> String {
        String(localized: "\(distanceText(units: units)), azimuth \(azimuthText)", comment: "VoiceOver value of a map measurement, e.g. 1.24 km, azimuth 312°")
    }

    var timingAdvance: [MeasureTimingAdvance] {
        let distance = meters
        let nr = Self.nrSpacingsKhz.map { spacing in
            MeasureTimingAdvance(rat: .nr, spacingKhz: spacing, steps: Self.steps(distance, per: Self.lteStepMeters * Double(Self.lteSpacingKhz) / Double(spacing)))
        }
        return nr + [
            MeasureTimingAdvance(rat: .lte, spacingKhz: nil, steps: Self.steps(distance, per: Self.lteStepMeters)),
            MeasureTimingAdvance(rat: .gsm, spacingKhz: nil, steps: Self.steps(distance, per: Self.gsmStepMeters)),
        ]
    }

    var timingAdvanceText: String {
        .gapJoined(timingAdvance.map { "\($0.label) \($0.steps)" })
    }

    private static func steps(_ distance: Double, per stepMeters: Double) -> Int {
        Int((distance / stepMeters).rounded())
    }

    private static let gsmStepMeters = 553.46
    private static let lteStepMeters = 78.07
    private static let lteSpacingKhz = 15
    private static let nrSpacingsKhz = [15, 30]
}

struct MeasureTimingAdvance: Equatable {
    let rat: Rat
    let spacingKhz: Int?
    let steps: Int

    var label: String {
        guard let spacingKhz else { return rat.name }
        return String(localized: "NR (\(spacingKhz) kHz)", comment: "Timing advance of an NR cell at this subcarrier spacing, e.g. NR (30 kHz)")
    }
}

struct SavedMeasurement: Identifiable {
    let id = UUID()
    let reading: MeasureReading
}
