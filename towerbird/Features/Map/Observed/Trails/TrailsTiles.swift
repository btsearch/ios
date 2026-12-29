import MapLibre
import UIKit

@MainActor
enum TrailsTiles {
    static let layerID = "bts-trails-fill"

    static func fill(style: MLNStyle, below: MLNStyleLayer) -> VectorTileFill<TrailsLayer> {
        VectorTileFill(style: style, below: { below }, sourceID: "bts-trails", layerID: layerID, sourceLayer: "trails", paint: paint)
    }

    private static func paint(_ fill: MLNFillStyleLayer, as layer: TrailsLayer, isDark: Bool) {
        if layer.isMine {
            fill.fillColor = NSExpression(mglJSONObject: TrailsPaint.readingsColor(isDark: isDark))
            fill.fillOpacity = NSExpression(forConstantValue: 1)
            fill.fillSortKey = NSExpression(forKeyPath: TrailsPaint.Key.samples)
        } else {
            fill.fillColor = NSExpression(mglJSONObject: TrailsPaint.levelColor(isDark: isDark))
            fill.fillOpacity = NSExpression(forConstantValue: TrailPalette.squareOpacity)
            fill.fillSortKey = NSExpression(forKeyPath: TrailsPaint.Key.level)
        }
        switch TrailsPaint.filter(rats: layer.rats, bands: layer.bands) {
        case .everything:
            fill.predicate = nil
            fill.isVisible = true
        case .nothing:
            fill.isVisible = false
        case let .only(predicate):
            fill.predicate = predicate
            fill.isVisible = true
        }
    }
}
