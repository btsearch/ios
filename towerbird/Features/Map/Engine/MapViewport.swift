import MapKit
import MapLibre

struct MapViewport {
    let region: MKCoordinateRegion
    let flatRegion: MKCoordinateRegion
    let zoom: Double
}

extension MLNMapView {
    private static let tiltedReach = 1.5

    var isTilted: Bool { camera.pitch >= 1 }

    var viewport: MapViewport {
        let zoom = zoomLevel
        let center = centerCoordinate
        let perPoint = MapZoom.degreesPerPoint(at: zoom)
        let heading = direction * .pi / 180
        let cosine = abs(cos(heading))
        let sine = abs(sin(heading))
        let width = Double(bounds.width)
        let height = Double(bounds.height)
        let flat = MKCoordinateRegion(center: center, span: MKCoordinateSpan(
            latitudeDelta: (width * sine + height * cosine) * perPoint * cos(center.latitude * .pi / 180),
            longitudeDelta: (width * cosine + height * sine) * perPoint
        ))
        let visible = visibleRegion
        guard isTilted else { return MapViewport(region: visible, flatRegion: flat, zoom: zoom) }
        let reach = MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: flat.span.latitudeDelta * Self.tiltedReach, longitudeDelta: flat.span.longitudeDelta * Self.tiltedReach))
        return MapViewport(region: visible.intersection(reach) ?? reach, flatRegion: flat, zoom: zoom)
    }

    private var visibleRegion: MKCoordinateRegion {
        let corners = visibleCoordinateBounds
        let center = CLLocationCoordinate2D(latitude: (corners.sw.latitude + corners.ne.latitude) / 2, longitude: (corners.sw.longitude + corners.ne.longitude) / 2)
        let span = MKCoordinateSpan(latitudeDelta: corners.ne.latitude - corners.sw.latitude, longitudeDelta: corners.ne.longitude - corners.sw.longitude)
        return MKCoordinateRegion(center: center, span: span)
    }
}

extension MKCoordinateRegion {
    func intersection(_ other: MKCoordinateRegion) -> MKCoordinateRegion? {
        let south = max(center.latitude - span.latitudeDelta / 2, other.center.latitude - other.span.latitudeDelta / 2)
        let north = min(center.latitude + span.latitudeDelta / 2, other.center.latitude + other.span.latitudeDelta / 2)
        let west = max(center.longitude - span.longitudeDelta / 2, other.center.longitude - other.span.longitudeDelta / 2)
        let east = min(center.longitude + span.longitudeDelta / 2, other.center.longitude + other.span.longitudeDelta / 2)
        guard north > south, east > west else { return nil }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (south + north) / 2, longitude: (west + east) / 2),
            span: MKCoordinateSpan(latitudeDelta: north - south, longitudeDelta: east - west)
        )
    }
}

// MapLibre counts zoom in 512 px tiles, not the usual 256
enum MapZoom {
    static let tileSide = 512.0

    static func level(of region: MKCoordinateRegion, width: CGFloat) -> Double {
        guard width > 0, region.span.longitudeDelta > 0 else { return 0 }
        return log2(360 * Double(width) / (tileSide * region.span.longitudeDelta))
    }

    static func level(fitting span: CLLocationDegrees, in size: CGSize, at latitude: CLLocationDegrees) -> Double? {
        guard size.width > 0, size.height > 0, span > 0 else { return nil }
        let across = log2(360 * Double(size.width) / (tileSide * span))
        let down = log2(360 * Double(size.height) * cos(latitude * .pi / 180) / (tileSide * span))
        return min(across, down)
    }

    static func degreesPerPoint(at zoom: Double) -> Double {
        360 / (tileSide * pow(2, zoom))
    }

    static func level(ofDegreesPerPoint degrees: Double) -> Double {
        log2(360 / (tileSide * degrees))
    }
}
