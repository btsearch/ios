import SwiftUI

struct MapSheetMetrics {
    let pictureSide: CGFloat
    let circleShare: CGFloat
    let headerHeight: CGFloat
    let top: CGFloat
    let bottom: CGFloat
    let betweenSections: CGFloat
    let underBasemapHeader: CGFloat
    let underLayersHeading: CGFloat
    let underCircle: CGFloat

    static let regular = MapSheetMetrics(
        pictureSide: BasemapButton.pictureSide, circleShare: 1, headerHeight: 36,
        top: 4, bottom: 24, betweenSections: 14, underBasemapHeader: 6, underLayersHeading: 10, underCircle: 6
    )

    // An iPhone on its side has about 57 pt less than the sheet needs
    static let tight = MapSheetMetrics(
        pictureSide: 48, circleShare: 0.88, headerHeight: 32,
        top: 0, bottom: 8, betweenSections: 8, underBasemapHeader: 4, underLayersHeading: 6, underCircle: 4
    )
}

extension EnvironmentValues {
    @Entry var mapSheetMetrics = MapSheetMetrics.regular
}
