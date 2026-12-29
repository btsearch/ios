import Foundation

struct ListItemIDs: Equatable {
    var stations: Set<Int>
    var sites: Set<Int>

    init(_ items: UserList.Items?) {
        stations = Set(items?.stationIds ?? [])
        sites = Set(items?.officialSiteIds ?? [])
    }

    mutating func insert(_ target: StationTarget) {
        if let id = target.stationID { stations.insert(id) }
        if let id = target.officialSiteID { sites.insert(id) }
    }

    mutating func remove(_ target: StationTarget) {
        if let id = target.stationID { stations.remove(id) }
        if let id = target.officialSiteID { sites.remove(id) }
    }
}
