import CoreLocation

enum MapFraming {
    case place, point

    private static let webTilesAcross = 1.6384

    var zoom: Int {
        switch self {
        case .place: 16
        case .point: 15
        }
    }

    var span: CLLocationDegrees {
        Self.webTilesAcross * 360 / pow(2, Double(zoom))
    }
}
