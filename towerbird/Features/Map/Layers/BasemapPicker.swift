import CoreLocation
import SwiftUI

struct BasemapPicker: View {
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.mapSheetMetrics) private var metrics
    @State private var previews: [MapBasemap: UIImage] = [:]
    @State private var sideBars: CGFloat = 0
    @ScaledMetric(relativeTo: .caption) private var narrowestColumn: CGFloat = 80

    private static let previewMeters: CLLocationDistance = 1800

    private struct PreviewLook: Equatable {
        let colorScheme: ColorScheme
        let appearance: AppSettings.Appearance
    }

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.underBasemapHeader) {
            BasemapHeader()
                .padding(.horizontal, 20)
            styles
        }
        .task(id: PreviewLook(colorScheme: colorScheme, appearance: settings.mapAppearance)) {
            await loadPreviews()
        }
    }

    private var styles: some View {
        let styles = AppSettings.MapStyle.allCases
        let narrowest = narrowestColumn
        let sideBars = sideBars
        // Read here, because the row's closures can miss cached previews that arrive at once
        let previews = previews
        return ScrollViewReader { row in
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: BasemapColumns.spacing) {
                    ForEach(styles) { style in
                        BasemapButton(style: style, preview: previews[basemap(for: style)], isSelected: settings.mapStyle == style) {
                            settings.mapStyle = style
                        }
                        .containerRelativeFrame(.horizontal) { width, _ in
                            BasemapColumns.width(in: width - sideBars, narrowest: narrowest, count: styles.count)
                        }
                    }
                }
                .padding(.horizontal, BasemapColumns.margin)
            }
            .scrollIndicators(.hidden)
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.leading + $0.safeAreaInsets.trailing } action: { self.sideBars = $0 }
            // Keeps the pictures and their taps out from under the buttons on the side of a folded Duo
            .clipped()
            .contentShape(.rect)
            .onAppear { row.scrollTo(settings.mapStyle.id, anchor: .center) }
            .onChange(of: settings.mapStyle) { _, style in
                withAnimation(.snappy) { row.scrollTo(style.id) }
            }
        }
        .sensoryFeedback(.selection, trigger: settings.mapStyle)
    }

    private func basemap(for style: AppSettings.MapStyle) -> MapBasemap {
        MapBasemap.resolve(style, appearance: settings.mapAppearance, prefersDark: colorScheme == .dark)
    }

    private func loadPreviews() async {
        let center = app.mapStore.controller.region.center
        let thumbnails = BasemapThumbnails.shared
        let basemaps = AppSettings.MapStyle.allCases.map(basemap(for:))
        let cached = thumbnails.cachedImages(around: center)
        for basemap in basemaps {
            if let image = cached[basemap] { previews[basemap] = image }
        }
        for basemap in basemaps where previews[basemap] == nil {
            guard let image = await thumbnails.image(of: basemap, around: center, meters: Self.previewMeters, side: BasemapButton.pictureSide) else { continue }
            guard !Task.isCancelled else { return }
            previews[basemap] = image
        }
    }
}
