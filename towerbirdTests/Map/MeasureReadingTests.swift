import CoreLocation
import Testing
@testable import towerbird

struct MeasureReadingTests {
    private let reading = MeasureReading(
        reference: CLLocationCoordinate2D(latitude: 50.25, longitude: 19.0),
        target: CLLocationCoordinate2D(latitude: 50.26, longitude: 19.0)
    )

    @Test func timingAdvanceListsNrPerSpacingThenLteAndGsmButNoUmts() {
        #expect(reading.timingAdvance == [
            MeasureTimingAdvance(rat: .nr, spacingKhz: 15, steps: 14),
            MeasureTimingAdvance(rat: .nr, spacingKhz: 30, steps: 28),
            MeasureTimingAdvance(rat: .lte, spacingKhz: nil, steps: 14),
            MeasureTimingAdvance(rat: .gsm, spacingKhz: nil, steps: 2),
        ])
        #expect(reading.timingAdvanceText == "NR (15 kHz) 14\u{2003}NR (30 kHz) 28\u{2003}LTE 14\u{2003}GSM 2")
    }

    @Test func theDistanceAndAzimuthAreMeasuredFromTheReference() {
        #expect(abs(reading.meters - 1112) < 1)
        #expect(reading.azimuthText == "0°")
    }

    @Test(arguments: [(359.7, "0°"), (359.3, "359°")])
    func anAzimuthJustUnderAFullCircleReadsAsNorth(bearing: Double, text: String) {
        let target = Geodesy.destination(from: reading.reference, distance: 1000, bearing: bearing)

        #expect(MeasureReading(reference: reading.reference, target: target).azimuthText == text)
    }

    private func steps(at meters: Double) -> [String: Int] {
        let reference = CLLocationCoordinate2D(latitude: 52.2297, longitude: 21.0122)
        let reading = MeasureReading(reference: reference, target: Geodesy.destination(from: reference, distance: meters, bearing: 45))
        return Dictionary(uniqueKeysWithValues: reading.timingAdvance.map { ($0.label, $0.steps) })
    }

    @Test func lteStepsUseTheExactSpeedOfLight() {
        let steps = steps(at: 7_850)

        #expect(steps["GSM"] == 14)
        #expect(steps["LTE"] == 101)
        #expect(steps["NR (15 kHz)"] == 101)
        #expect(steps["NR (30 kHz)"] == 201)
    }
}
