import MapLibre

extension MLNMapView {
    static func configured() -> MLNMapView {
        MapNetwork.install()
        let mapView = MLNMapView(frame: .zero, styleJSON: MapBasemap.placeholderStyle)
        mapView.showsLogoView = false
        mapView.showsAttributionButton = false
        mapView.shouldRequestAuthorizationToUseLocationServices = false
        return mapView
    }
}
