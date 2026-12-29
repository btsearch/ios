import CoreLocation

enum ListEntry: Identifiable {
    case database(Station)
    case register(OfficialSite)

    var id: StationTarget {
        switch self {
        case let .database(station): .database(station.id)
        case let .register(site): .register(site.id)
        }
    }

    var station: Station? {
        guard case let .database(station) = self else { return nil }
        return station
    }

    var site: OfficialSite? {
        guard case let .register(site) = self else { return nil }
        return site
    }

    var operatorId: Int? {
        switch self {
        case let .database(station): station.operatorId
        case let .register(site): site.operatorId
        }
    }

    var code: String? {
        switch self {
        case let .database(station): station.displayID
        case let .register(site): site.code
        }
    }

    var city: String? {
        switch self {
        case let .database(station): station.location?.city
        case let .register(site): site.location?.city
        }
    }

    var address: String? {
        switch self {
        case let .database(station): station.location?.address
        case let .register(site): site.location?.address
        }
    }

    var coordinate: CLLocationCoordinate2D? {
        station?.location?.coordinate ?? site?.location?.coordinate
    }

    var changedAt: Date {
        switch self {
        case let .database(station): station.updatedAt ?? station.createdAt ?? .distantPast
        case let .register(site): site.updatedAt ?? site.createdAt ?? .distantPast
        }
    }
}
