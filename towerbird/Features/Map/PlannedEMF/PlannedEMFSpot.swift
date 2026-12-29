import CoreLocation
import Foundation

struct PlannedEMFSpot: Identifiable, Hashable, Sendable, Positioned {
    static let snapDistance: CLLocationDistance = 10

    let id: String
    let latitude: Double
    let longitude: Double
    let locationID: Int?
    let entries: [PlannedEMFMeasurement]
    let brands: [OperatorBrand]

    var selection: MapSelection { .plannedEMF(id) }

    var accessibilityLabel: String {
        ([String(localized: "Planned EMF")] + brands.map(\.displayName)).joined(separator: ", ")
    }

    static func spots(from measurements: [PlannedEMFMeasurement], on pins: [MapPin], brand: (Int?) -> OperatorBrand) -> [PlannedEMFSpot] {
        var locationsByStation: [Int: MapPin] = [:]
        for pin in pins {
            guard case .location = pin.id else { continue }
            for stationID in pin.stationIDs { locationsByStation[stationID] = pin }
        }
        let placed = measurements.map { measurement -> (pin: MapPin?, measurement: PlannedEMFMeasurement) in
            let pin = measurement.stationId
                .flatMap { locationsByStation[$0] }
                .flatMap { Geodesy.distance($0.coordinate, measurement.coordinate) <= snapDistance ? $0 : nil }
            return (pin: pin, measurement: measurement)
        }
        let groups = placed.groupedInOrder { $0.pin.flatMap(\.id.featureID) ?? "point-" + $0.measurement.coordinate.exactKey }
        return groups.map { group in
            let pin = group.elements[0].pin
            let entries = PlannedEMFMeasurement.ordered(group.elements.map { $0.measurement }, brand: brand)
            let coordinate = pin?.coordinate ?? group.elements[0].measurement.coordinate
            var locationID: Int?
            if case let .location(id) = pin?.id { locationID = id }
            let brands = entries.map { brand($0.operatorId) }.drawingOrder
            return PlannedEMFSpot(
                id: group.key,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                locationID: locationID,
                entries: entries,
                brands: brands
            )
        }
    }
}
