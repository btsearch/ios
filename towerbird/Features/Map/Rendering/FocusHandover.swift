struct FocusHandover<Shape> {
    private(set) var locationID: String?
    private(set) var isPending = false
    private var shapes: [Shape] = []
    private var departing: [(locationID: String, shapes: [Shape])] = []

    var leaving: [Shape] { departing.flatMap(\.shapes) }

    mutating func show(_ shapes: [Shape], of locationID: String?) {
        if locationID != self.locationID {
            if let previous = self.locationID { departing.append((previous, self.shapes)) }
            departing.removeAll { $0.locationID == locationID }
            isPending = true
        }
        self.locationID = locationID
        self.shapes = shapes
    }

    mutating func finish() {
        departing = []
        isPending = false
    }
}
