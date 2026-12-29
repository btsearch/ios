import MapLibre
import UIKit

struct VectorTilesKey: Equatable {
    let tileJSON: URL
    let attempt: Int
}

protocol VectorTileLayer: Equatable {
    var tileJSON: URL { get }
    var attempt: Int { get }
}

extension VectorTileLayer {
    var tilesKey: VectorTilesKey { VectorTilesKey(tileJSON: tileJSON, attempt: attempt) }
}

@MainActor
final class VectorTileFill<Layer: VectorTileLayer> {
    typealias Paint = @MainActor (_ fill: MLNFillStyleLayer, _ layer: Layer, _ isDark: Bool) -> Void

    private var fill: MLNFillStyleLayer?
    private var source: MLNVectorTileSource?
    private var shown: Layer?
    private var isDark = false
    private let style: MLNStyle
    private let below: () -> MLNStyleLayer
    private let sourceID: String
    private let layerID: String
    private let sourceLayer: String
    private let paint: Paint

    init(style: MLNStyle, below: @escaping () -> MLNStyleLayer, sourceID: String, layerID: String, sourceLayer: String, paint: @escaping Paint) {
        self.style = style
        self.below = below
        self.sourceID = sourceID
        self.layerID = layerID
        self.sourceLayer = sourceLayer
        self.paint = paint
    }

    func show(_ layer: Layer?, isDark: Bool) {
        guard layer != shown || isDark != self.isDark else { return }
        if layer?.tilesKey != shown?.tilesKey {
            replace(with: layer?.tileJSON)
        }
        shown = layer
        self.isDark = isDark
        guard let layer, let fill else { return }
        paint(fill, layer, isDark)
    }

    private func replace(with tileJSON: URL?) {
        if let fill { style.removeLayer(fill) }
        if let source { style.removeSource(source) }
        fill = nil
        source = nil
        guard let tileJSON else { return }
        let source = MLNVectorTileSource(identifier: sourceID, configurationURL: tileJSON)
        style.addSource(source)
        let fill = MLNFillStyleLayer(identifier: layerID, source: source)
        fill.sourceLayerIdentifier = sourceLayer
        fill.fillAntialiased = NSExpression(forConstantValue: false)
        style.insertLayer(fill, below: below())
        self.source = source
        self.fill = fill
    }
}
