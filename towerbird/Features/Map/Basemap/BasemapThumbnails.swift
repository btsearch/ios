import CoreLocation
import UIKit

@MainActor
final class BasemapThumbnails {
    static let shared = BasemapThumbnails()

    private struct Area: Hashable {
        let latitude: Int
        let longitude: Int

        private static let step: CLLocationDegrees = 0.1

        init(around center: CLLocationCoordinate2D) {
            latitude = Int((center.latitude / Self.step).rounded())
            longitude = Int((center.longitude / Self.step).rounded())
        }
    }

    private struct Key: Hashable {
        let basemap: MapBasemap
        let area: Area
    }

    private var latestArea: Area?
    private var images: [Key: UIImage] = [:]
    private var pending: [Key: Task<UIImage?, Never>] = [:]

    func cachedImages(around center: CLLocationCoordinate2D) -> [MapBasemap: UIImage] {
        let area = Area(around: center)
        latestArea = area
        var found: [MapBasemap: UIImage] = [:]
        for (key, image) in images where key.area == area {
            found[key.basemap] = image
        }
        return found
    }

    func image(of basemap: MapBasemap, around center: CLLocationCoordinate2D, meters: CLLocationDistance, side: CGFloat) async -> UIImage? {
        let key = Key(basemap: basemap, area: Area(around: center))
        latestArea = key.area
        if let image = images[key] { return image }
        if let task = pending[key] { return await task.value }
        let frame = MapFrame(around: center, meters: meters, in: CGSize(width: side, height: side))
        let task = Task { await MapSnapshot.image(of: basemap, frame: frame) }
        pending[key] = task
        let image = await task.value
        pending[key] = nil
        if let image, key.area == latestArea {
            images = images.filter { $0.key.area == key.area }
            images[key] = image
        }
        return image
    }
}
