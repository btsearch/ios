import CoreGraphics

enum MapPanelContent: Hashable {
    case selection(MapSelection, stationID: Int?)
    case tool(MapStore.Panel)

    init(_ presented: PresentedSelection) {
        self = .selection(presented.selection, stationID: presented.focus?.stationID)
    }
}

struct MapPanelFit: Equatable {
    let height: CGFloat
    var offersMore = false
}
