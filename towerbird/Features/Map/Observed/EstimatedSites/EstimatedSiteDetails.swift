import Foundation

struct EstimatedSiteDetails: Equatable {
    enum Placement: Equatable {
        case tooFewReadings
        case within(radiusMeters: Int, confidence: Double)
        case atLocation(address: String?, probability: Double)
        case atRegisterSite(address: String?, register: String?, probability: Double)
        case atEstimatedSite(name: String?, probability: Double)
        case atStation(address: String?, spotMeters: Double? = nil)
    }

    enum MeasuredBy: Equatable {
        case you
        case people(Int)
    }

    struct Line: Equatable {
        let text: String
        let hint: String?
        var detail: String?
    }

    let title: String
    let placement: Placement?
    let linked: LinkedStation?
    let measuredBy: MeasuredBy?
    let lastSeen: Date?
    let isOwnNoteShown: Bool

    init(_ station: EstimatedStation, names: PlacementNames = .init()) {
        let named = station.named
        title = station.title
        placement = Self.placement(of: named, names: names)
        linked = station.linked
        measuredBy = station.people.map { !named.isPublic && $0 <= 1 ? .you : .people($0) }
        lastSeen = APIDate.day(station.lastSeenOn)
        isOwnNoteShown = named.waitsForConfirmation
    }

    var isAtStation: Bool {
        guard case .atStation = placement else { return false }
        return true
    }

    var titleHint: String {
        isAtStation ? String(localized: "Measured cells, shown at the matched station") : String(localized: "Position calculated from measurements")
    }

    func placementLine(units: UnitSystem) -> Line? {
        switch placement {
        case .tooFewReadings:
            return Line(text: String(localized: "Too few readings to place the station"), hint: nil)
        case let .within(radius, confidence):
            let percent = Self.percent(confidence)
            return Line(
                text: String(localized: "Within \(Formatting.distance(Double(radius), units: units)) (\(percent))"),
                hint: String(localized: "There's a \(percent) chance the station is within this radius")
            )
        case let .atLocation(address, probability):
            let percent = Self.percent(probability)
            return Self.snapLine(percent, address.map { String(localized: "At location: \($0) (\(percent))") })
        case let .atRegisterSite(address, register, probability):
            let percent = Self.percent(probability)
            return Self.snapLine(percent, address.map { address in
                guard let register else { return String(localized: "At a station from the register: \(address) (\(percent))") }
                return String(localized: "At a station from the \(register) register: \(address) (\(percent))")
            })
        case let .atEstimatedSite(name, probability):
            let percent = Self.percent(probability)
            return Self.snapLine(percent, name.map { String(localized: "At estimated station \($0) (\(percent))") })
        case let .atStation(address, spotMeters):
            let text = address.map { String(localized: "At the matched station: \($0)") } ?? String(localized: "At the matched station")
            let spot = spotMeters.map { String(localized: "Measurements point to a spot \(Formatting.distance($0, units: units)) away") }
            return Line(text: text, hint: nil, detail: spot)
        case nil:
            return nil
        }
    }

    var measuredByText: String? {
        switch measuredBy {
        case .you: String(localized: "Measured only by you")
        case let .people(count): String(localized: "Measured by \(count) people")
        case nil: nil
        }
    }

    var lastSeenText: String? {
        lastSeen.map { String(localized: "last \(Formatting.shortDate($0))") }
    }

    private static func snapLine(_ percent: String, _ named: String?) -> Line {
        Line(
            text: named ?? String(localized: "At a known place (\(percent))"),
            hint: String(localized: "How likely it is that the station is right here")
        )
    }

    private static func placement(of site: EstimatedSite, names: PlacementNames) -> Placement? {
        switch site.placement {
        case nil:
            nil
        case let .fit(radius, confidence):
            site.hasTooFewReadings ? .tooFewReadings : .within(radiusMeters: radius, confidence: confidence)
        case let .snap(.location(address, city), probability):
            .atLocation(address: addressLine(address, city), probability: probability)
        case let .snap(.registerSite(address, city), probability):
            .atRegisterSite(address: addressLine(address, city), register: names.register, probability: probability)
        case let .snap(.estimatedSite(_), probability):
            .atEstimatedSite(name: names.site, probability: probability)
        case let .atStation(_, address, city, spotMeters):
            .atStation(address: addressLine(address, city), spotMeters: spotMeters)
        }
    }

    private static func addressLine(_ address: String?, _ city: String?) -> String? {
        String.commaJoined(address, city).nonBlankValue
    }

    private static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}
