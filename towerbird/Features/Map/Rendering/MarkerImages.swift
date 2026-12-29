import MapLibre
import UIKit

@MainActor
final class MarkerImages {
    private var registered: Set<String> = []
    private var known: [String: MarkerImage] = [:]

    func reset() {
        registered.removeAll()
    }

    func register(_ images: Set<MarkerImage>, in style: MLNStyle, traits: UITraitCollection) {
        for image in images {
            let name = image.name
            known[name] = image
            guard registered.insert(name).inserted else { continue }
            style.setImage(MarkerRenderer.shared.image(image, traits: traits), forName: name)
        }
    }

    func image(named name: String, traits: UITraitCollection) -> UIImage? {
        guard let image = known[name] else { return nil }
        registered.insert(name)
        return MarkerRenderer.shared.image(image, traits: traits)
    }
}
