import Foundation

struct LayerConditions {
    var switchedOn: Set<MapSheetLayer> = []
    var zoomedOut: Set<MapSheetLayer> = []
    var countries: [Country] = []
    var observations = ObservationsState.unknown
    var privateCountries: PrivateCountries?

    func isAvailable(_ layer: MapSheetLayer) -> Bool {
        if layer == .stations { return true }
        if let mapLayer = layer.mapLayer { return mapLayer.isAvailable(in: countries) }
        if observations == .off { return false }
        return layer != .trails || privateCountries != .all
    }

    func asksToZoomIn(_ layer: MapSheetLayer) -> Bool {
        switchedOn.contains(layer) && zoomedOut.contains(layer) && isAvailable(layer)
    }

    func canSwitch(_ layer: MapSheetLayer) -> Bool {
        switchedOn.contains(layer) || isAvailable(layer)
    }
}

extension MapStore {
    var layerConditions: LayerConditions {
        LayerConditions(
            switchedOn: Set(MapSheetLayer.allCases.filter(isSwitchedOn)),
            zoomedOut: Set(MapSheetLayer.allCases.filter(isZoomedOut)),
            countries: countriesInView,
            observations: observed.layers.observations,
            privateCountries: observed.trails.privateCountries
        )
    }

    func switchLayer(_ layer: MapSheetLayer, on isOn: Bool) {
        switch layer {
        case .stations: showsStations = isOn
        case .azimuths: setShowing(.azimuths, isOn)
        case .microwaveLinks: setShowing(.microwaveLinks, isOn)
        case .plannedEMF: setShowing(.plannedEMF, isOn)
        case .trails: observed.setTrailsShown(isOn)
        case .estimatedStations: observed.setEstimatedSitesShown(isOn)
        }
    }

    private func isSwitchedOn(_ layer: MapSheetLayer) -> Bool {
        switch layer {
        case .stations: showsStations
        case .azimuths: isShowing(.azimuths)
        case .microwaveLinks: isShowing(.microwaveLinks)
        case .plannedEMF: isShowing(.plannedEMF)
        case .trails: observed.layers.preferences.showsTrails
        case .estimatedStations: observed.layers.preferences.showsEstimatedSites
        }
    }

    private func isZoomedOut(_ layer: MapSheetLayer) -> Bool {
        if let mapLayer = layer.mapLayer { return !drawnLayers.contains(mapLayer) }
        return layer == .trails && observed.trails.isZoomedOut
    }
}
