import CoreLocation
import Foundation
import Testing
@testable import towerbird

struct FormattingTests {
    private let point = CLLocationCoordinate2D(latitude: 52.23157, longitude: 21.00672)

    private static func localized(_ english: String) -> String {
        english.replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".")
    }

    @Test func decimalAndDmsCoordinatesIgnoreTheLocale() {
        #expect(Formatting.coordinate(point) == "52.23157, 21.00672")
        #expect(Formatting.dmsCoordinate(point) == "52°13'53.7\"N 21°0'24.2\"E")
    }

    @Test(arguments: [
        (347.0, UnitSystem.metric, "350 m"),
        (1_234.0, UnitSystem.metric, "1.2 km"),
        (300.0, UnitSystem.imperial, "980 ft"),
        (1_234.0, UnitSystem.imperial, "0.8 mi"),
        (15_400.0, UnitSystem.imperial, "9.6 mi"),
    ])
    func aDistanceRoundsToItsUnit(meters: Double, units: UnitSystem, expected: String) {
        #expect(Formatting.distance(meters, units: units) == Self.localized(expected))
    }

    @Test(arguments: [
        (997.0, UnitSystem.metric, "1.0 km"),
        (303.9, UnitSystem.imperial, "0.2 mi"),
        (99_960.0, UnitSystem.metric, "100 km"),
    ])
    func aDistanceNeverReadsAsAThousandOfTheSmallUnit(meters: Double, units: UnitSystem, expected: String) {
        #expect(Formatting.distance(meters, units: units) == Self.localized(expected))
    }

    @Test(arguments: [
        (999.6, UnitSystem.metric, "1.00 km"),
        (999.4, UnitSystem.metric, "999 m"),
        (1_234.0, UnitSystem.metric, "1.23 km"),
    ])
    func aPreciseDistanceSwitchesUnitAfterRounding(meters: Double, units: UnitSystem, expected: String) {
        #expect(Formatting.preciseDistance(meters, units: units) == Self.localized(expected))
    }

    @Test func anExactHalfRoundsAwayFromZero() {
        let half = CLLocationCoordinate2D(latitude: 0.015625, longitude: -0.015625)
        #expect(Formatting.coordinate(half) == "0.01563, -0.01563")
    }
}
