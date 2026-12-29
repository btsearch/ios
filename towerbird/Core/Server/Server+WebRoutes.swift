import Foundation

extension Server {
    enum AccountSettingsTab: String {
        case profile, security, account
    }

    enum MapFocus {
        case registerLocation(Int)
        case registerSite(Int)
        case microwaveLink(Int)
        case estimatedSite(Int)
    }

    func accountSettingsPage(_ tab: AccountSettingsTab) -> URL {
        web("settings?tab=\(tab.rawValue)")
    }

    func userPage(_ username: String) -> URL {
        web("users/\(username.urlPathSegment)")
    }

    var huntersPage: URL { web("hunters") }

    var contactPage: URL { web("contact") }

    func listPage(_ id: String) -> URL {
        web("lists/\(id.urlPathSegment)")
    }

    func stationPage(_ id: Int) -> URL {
        web("stations/\(id)")
    }

    func locationPage(_ id: Int) -> URL {
        web("locations/\(id)")
    }

    func submissionEditPage(_ id: String) -> URL {
        web("submission?edit=\(id)")
    }

    func mapPage(latitude: Double, longitude: Double, zoom: Int, focus: MapFocus? = nil) -> URL {
        let selection = switch focus {
        case let .registerLocation(id)?: "~fu~L\(id)"
        case let .registerSite(id)?: "~fu~U\(id)"
        case let .microwaveLink(id)?: "~fr~R\(id)"
        case let .estimatedSite(id)?: "~f~E\(id)"
        case nil: ""
        }
        return web(String(format: "#map=%ld/%.5f/%.5f", zoom, latitude, longitude) + selection)
    }

    func mapPage(for location: OfficialLocation) -> URL {
        mapPage(latitude: location.latitude, longitude: location.longitude, zoom: 16, focus: .registerLocation(location.id))
    }

    func mapPage(for site: OfficialSite) -> URL? {
        guard let location = site.location else { return nil }
        return mapPage(latitude: location.latitude, longitude: location.longitude, zoom: 16, focus: .registerSite(site.id))
    }
}
