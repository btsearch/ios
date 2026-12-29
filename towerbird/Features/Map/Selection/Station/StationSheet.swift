import SwiftUI

struct StationSheet: View {
    let focus: StationFocus
    let pin: MapPin?
    let page: StationPage
    let isExpanded: Bool
    let fitHeight: (CGFloat) -> Void
    let expand: () -> Void
    let back: (() -> Void)?
    let close: () -> Void

    var body: some View {
        let model = page.database(focus.stationID, cached: nil)
        GrowingStationSheet(page: page, isExpanded: isExpanded, fitHeight: fitHeight, close: close) { fitCard in
            StationCompactSheet(
                focus: focus,
                pin: pin,
                model: model,
                fitHeight: fitCard,
                expand: expand,
                back: back,
                close: close
            )
        }
    }
}
