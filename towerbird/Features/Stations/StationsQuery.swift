import CoreLocation
import Foundation

struct StationsQuery: Equatable {
    enum Order: Equatable {
        case nearest(latitude: Double, longitude: Double)
        case sorted(StationSort)
    }

    static let filterPause: Duration = .milliseconds(250)
    static let anchorDistance: CLLocationDistance = 250

    let filters: MapFilters
    let bandIDs: [String]
    let order: Order

    var path: String { filters.searchText.isEmpty ? "/stations" : "/search" }

    var coordinate: CLLocationCoordinate2D? {
        guard case let .nearest(latitude, longitude) = order else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var sort: StationSort {
        guard case let .sorted(sort) = order else { return .nearest }
        return sort
    }

    static func anchor(loadedAt: CLLocation?, here: CLLocation) -> CLLocationCoordinate2D {
        guard let loadedAt, loadedAt.distance(from: here) < anchorDistance else { return here.coordinate }
        return loadedAt.coordinate
    }

    func pause(after loaded: StationsQuery?, typed: Bool) -> Duration? {
        guard let loaded else { return nil }
        var loadedFilters = loaded.filters
        loadedFilters.query = filters.query
        guard loadedFilters == filters, loaded.bandIDs == bandIDs else { return Self.filterPause }
        guard loaded.filters.query != filters.query else { return nil }
        return typed ? InputPause.typing : nil
    }
}
