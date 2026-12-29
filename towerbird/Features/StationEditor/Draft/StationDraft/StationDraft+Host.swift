import Foundation

extension StationDraft {
    var hostInPlace: Int? { isMovingAlone ? nil : form.hostStationID }

    var hostLocationID: Int? {
        form.place.point.locationID ?? station?.location?.id
    }

    var hostsOthers: Bool {
        guard let id = station?.id else { return false }
        return neighbours?.value?.contains { $0.hostStationId == id } == true
    }

    var hostCandidates: [Station] {
        guard !isMovingAlone, !hostsOthers, let neighbours = neighbours?.value else { return [] }
        return neighbours.filter { $0.id != station?.id && $0.hostStationId == nil && ($0.operatorId == nil || $0.operatorId != form.operatorID) }
    }

    var hostMessage: String? {
        guard conventions.allowsHostStations, let host = hostInPlace, host != station?.hostStationId, let neighbours else { return nil }
        guard let stations = neighbours.value else {
            guard case .failed = neighbours else { return nil }
            return String(localized: "Host station: couldn't load the stations at this location to check it.")
        }
        guard let candidate = stations.first(where: { $0.id == host }) else {
            return String(localized: "Host station: must be at the same location.")
        }
        if hostsOthers { return String(localized: "Host station: other stations run on this station's hardware, so it can't be virtual.") }
        if candidate.operatorId != nil, candidate.operatorId == form.operatorID {
            return String(localized: "Host station: must belong to another operator.")
        }
        if candidate.hostStationId != nil { return String(localized: "Host station: the station you chose is virtual itself.") }
        return nil
    }
}
