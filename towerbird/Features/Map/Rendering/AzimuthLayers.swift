import MapLibre
import UIKit

@MainActor
final class AzimuthLayers {
    let fill: MLNFillStyleLayer
    let outline: MLNLineStyleLayer
    let label: MLNSymbolStyleLayer
    private let isFocus: Bool
    private var lineMode: Bool?

    static let focusedState = "focused"
    private static let featureIsFocused: [Any] = ["boolean", ["feature-state", focusedState], false]
    private static let focusFillOpacity = 0.3
    private static let focusOutlineOpacity = 0.9
    private static let omniLabelLift = 2.2

    private static var omniLabelOffset: NSExpression {
        NSExpression(mglJSONObject: ["case", ["==", ["get", FeatureKey.omni], 1], ["literal", [0, -omniLabelLift]], ["literal", [0, 0]]])
    }

    var all: [MLNStyleLayer] { [fill, outline, label] }

    init(prefix: String, source: MLNShapeSource, labels: MLNShapeSource, basemap: MapBasemap, isFocus: Bool) {
        self.isFocus = isFocus
        let color = MapStyleLayers.featureColor

        fill = MLNFillStyleLayer(identifier: "\(prefix)-fill", source: source)
        fill.predicate = Self.isKind(AzimuthKind.fill, AzimuthKind.wedge)
        fill.fillColor = color
        fill.fillOpacity = isFocus ? Self.whenFocused(Self.focusFillOpacity) : Self.unlessFocused([(13, 0.15), (17, 0.3)])

        outline = MLNLineStyleLayer(identifier: "\(prefix)-outline", source: source)
        outline.predicate = Self.isKind(AzimuthKind.outline, AzimuthKind.wedge)
        outline.lineColor = color

        label = MLNSymbolStyleLayer(identifier: "\(prefix)-label", source: labels)
        label.text = NSExpression(forKeyPath: FeatureKey.label)
        label.textFontNames = NSExpression(forConstantValue: basemap.labelFonts)
        label.textFontSize = MapStyleLayers.byZoom([(14, 10), (18, 14)])
        label.textOffset = Self.omniLabelOffset
        label.textAllowsOverlap = NSExpression(forConstantValue: isFocus)
        label.textIgnoresPlacement = NSExpression(forConstantValue: isFocus)
        label.textColor = NSExpression(forConstantValue: UIColor(hex: 0x111111))
        label.textHaloColor = NSExpression(forConstantValue: UIColor(white: 1, alpha: 0.9))
        label.textHaloWidth = NSExpression(forConstantValue: 2)
        showLabels(except: nil)
    }

    func showLabels(except id: String?) {
        let isLabel = MapStyleLayers.has(FeatureKey.label)
        guard let id else {
            label.predicate = isLabel
            return
        }
        let isOtherStation = NSPredicate(format: "%K != %@", FeatureKey.id, id)
        label.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [isLabel, isOtherStation])
    }

    func setLineMode(_ enabled: Bool) {
        guard lineMode != enabled else { return }
        lineMode = enabled
        if enabled {
            let omni: [Any] = ["==", ["get", FeatureKey.omni], 1]
            outline.lineWidth = NSExpression(mglJSONObject: [
                "interpolate", ["linear"], ["zoom"],
                13, ["case", omni, 1, 1.5],
                15, ["case", omni, 1.4, 3],
                17, ["case", omni, 1.8, 4.5],
                18, ["case", omni, 2, 5.5],
            ])
            outline.lineOpacity = isFocus ? Self.whenFocused(Self.focusOutlineOpacity) : Self.unlessFocused([(13, 0.4), (15, 0.7), (17, 0.9)])
        } else {
            outline.lineWidth = MapStyleLayers.byZoom([(13, 1), (18, 2)])
            outline.lineOpacity = isFocus ? Self.whenFocused(Self.focusOutlineOpacity) : Self.unlessFocused([(13, 0.5), (17, 0.85)])
        }
    }

    private static func isKind(_ kinds: Int...) -> NSPredicate {
        NSPredicate(format: "%K IN %@", FeatureKey.kind, kinds as NSArray)
    }

    private static func whenFocused(_ opacity: Double) -> NSExpression {
        NSExpression(mglJSONObject: ["case", featureIsFocused, opacity, 0] as [Any])
    }

    // State only repaints a station's wedges, a predicate would lay them all out again
    private static func unlessFocused(_ stops: [(zoom: Double, value: Double)]) -> NSExpression {
        let head: [Any] = ["interpolate", ["linear"], ["zoom"]]
        return NSExpression(mglJSONObject: head + stops.flatMap { [$0.zoom, ["case", featureIsFocused, 0, $0.value] as [Any]] as [Any] })
    }
}
