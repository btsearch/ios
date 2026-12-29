import SwiftUI

struct BasemapHeader: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.mapSheetMetrics) private var metrics

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                MapSheetHeading(title: "Map style")
                    .fixedSize()
                Spacer(minLength: 0)
                appearance
            }
            VStack(alignment: .leading, spacing: 8) {
                MapSheetHeading(title: "Map style")
                appearance
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: metrics.headerHeight)
    }

    @ViewBuilder
    private var appearance: some View {
        if settings.mapStyle.hasVariants {
            AppearanceSegments(selection: Bindable(settings).mapAppearance)
        }
    }
}
