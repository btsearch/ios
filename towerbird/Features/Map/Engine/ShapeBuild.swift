import MapLibre

struct ShapeBuild: Sendable {
    struct AzimuthInput: Sendable {
        let pins: [MapPin]
        let style: AzimuthStyle
    }

    // Built once off the main thread, then only read on it
    struct Shapes: @unchecked Sendable {
        let points: MapFeatures.Built?
        let azimuths: MapFeatures.Azimuths?
        let links: MLNShapeCollectionFeature?
    }

    var points: [MapPin]?
    var azimuths: AzimuthInput?
    var links: [MicrowaveLinkGroup]?

    var isEmpty: Bool { points == nil && azimuths == nil && links == nil }

    func shapes() -> Shapes {
        Shapes(
            points: points.map(MapFeatures.points),
            azimuths: azimuths.map { MapFeatures.azimuths($0.pins, style: $0.style) },
            links: links.map(MapFeatures.links)
        )
    }
}
