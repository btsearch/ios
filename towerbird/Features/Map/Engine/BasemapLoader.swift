import MapLibre

@MainActor
final class BasemapLoader {
    private(set) var basemap: MapBasemap?
    private var retryDelay = BasemapLoader.firstRetryDelay
    private var retryTask: Task<Void, Never>?

    private static let firstRetryDelay = Duration.seconds(2)
    private static let longestRetryDelay = Duration.seconds(30)

    func load(_ basemap: MapBasemap, into mapView: MLNMapView) {
        self.basemap = basemap
        retryTask?.cancel()
        retryDelay = Self.firstRetryDelay
        mapView.maximumZoomLevel = basemap.maxZoom
        mapView.backgroundColor = basemap.background
        Self.apply(basemap.style, to: mapView)
    }

    func didLoad() {
        retryDelay = Self.firstRetryDelay
    }

    func retryLater(in mapView: MLNMapView) {
        guard let basemap else { return }
        let delay = retryDelay
        retryDelay = min(retryDelay * 2, Self.longestRetryDelay)
        retryTask?.cancel()
        retryTask = Task { [weak self, weak mapView] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, let mapView, self.basemap == basemap else { return }
            Self.apply(basemap.style, to: mapView)
        }
    }

    private static func apply(_ style: MapBasemap.Style, to mapView: MLNMapView) {
        switch style {
        case let .url(url): mapView.styleURL = url
        case let .json(json): mapView.styleJSON = json
        }
    }
}
