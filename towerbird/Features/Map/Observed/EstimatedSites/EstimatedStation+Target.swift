extension EstimatedStation {
    var target: StationTarget {
        guard let linked, linked.isMatched else { return .estimated(id) }
        return .database(linked.stationID)
    }
}
