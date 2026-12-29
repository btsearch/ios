import MapKit
import UIKit

struct FittedCamera {
    let center: CLLocationCoordinate2D
    let zoom: Double

    init(fitting box: BBox, around place: CLLocationCoordinate2D, in size: CGSize, padding: UIEdgeInsets, minimumZoom: Double) {
        let room = CGSize(width: size.width - padding.left - padding.right, height: size.height - padding.top - padding.bottom)
        let widest = MapZoom.degreesPerPoint(at: minimumZoom)
        let latitudeScale = cos(place.latitude * .pi / 180)
        let span = MKCoordinateSpan(latitudeDelta: room.height * widest * latitudeScale, longitudeDelta: room.width * widest)
        let shown = box.trimmed(to: span, keeping: place)
        let perPoint = max((shown.east - shown.west) / room.width, (shown.north - shown.south) / latitudeScale / room.height)
        center = CLLocationCoordinate2D(
            latitude: (shown.south + shown.north) / 2 - (padding.bottom - padding.top) / 2 * perPoint * latitudeScale,
            longitude: (shown.west + shown.east) / 2 + (padding.right - padding.left) / 2 * perPoint
        )
        zoom = max(MapZoom.level(ofDegreesPerPoint: perPoint), minimumZoom)
    }
}
