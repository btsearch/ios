import MapLibre
import os
import UIKit

@MainActor
enum MapSnapshot {
    static func image(of basemap: MapBasemap, frame: MapFrame) async -> UIImage? {
        guard let url = styleURL(of: basemap) else { return nil }
        MapNetwork.install()
        let camera = MLNMapCamera()
        camera.centerCoordinate = frame.center
        let options = MLNMapSnapshotOptions(styleURL: url, camera: camera, size: frame.size)
        options.zoomLevel = frame.zoom
        options.showsLogo = false
        options.showsAttribution = false
        let snapshotter = MLNMapSnapshotter(options: options)
        let image: UIImage? = await withCheckedContinuation { continuation in
            snapshotter.start { snapshot, error in
                if let error { Logger.map.error("Map picture not drawn: \(error.localizedDescription)") }
                continuation.resume(returning: snapshot?.image)
            }
        }
        return image
    }

    private static func styleURL(of basemap: MapBasemap) -> URL? {
        switch basemap.style {
        case let .url(url):
            return url
        case let .json(json):
            let url = URL.cachesDirectory.appending(path: "basemap-\(basemap.rawValue).json")
            do {
                try Data(json.utf8).write(to: url, options: .atomic)
                return url
            } catch {
                Logger.map.error("Map style not written for its picture: \(error.localizedDescription)")
                return nil
            }
        }
    }
}
