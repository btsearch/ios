import Foundation

struct TrailSwitches: Equatable {
    let showsTrails: Bool
    let observationsOn: Bool
    var isCoverageShown = false
    var mine = false
    var mineOffered = false
    var mineAvailable = false
}

struct TrailScene {
    let networks: [Operator]
    let picked: Int?
    let filters: MapFilters
    let countryCodes: [String]
    let bands: [Band]
    let sharesObservations: (String?) -> Bool

    var gap: TrailsGap? {
        if networks.isEmpty { return .noNetworks }
        if PrivateCountries(countryCodes, sharesObservations: sharesObservations) == .all { return .allPrivate }
        return nil
    }
}

enum TrailsContent: Equatable {
    case gap(TrailsGap)
    case legend(TrailsLegend)

    var legend: TrailsLegend? {
        guard case let .legend(legend) = self else { return nil }
        return legend
    }
}

struct TrailsPick: Equatable {
    let content: TrailsContent
    var bands: TrailBands?

    static func make(_ switches: TrailSwitches, scene: TrailScene) -> TrailsPick? {
        guard switches.showsTrails, switches.observationsOn, !switches.isCoverageShown else { return nil }
        if let gap = scene.gap { return TrailsPick(content: .gap(gap)) }
        let networks = scene.networks
        let operatorIDs = scene.filters.operatorIDs
        let shown = networks.first { $0.id == scene.picked } ?? networks.first { operatorIDs.contains($0.id) } ?? networks[0]
        let isPrivate = !scene.sharesObservations(shown.countryCode)
        let mineShown = switches.mine && switches.mineAvailable && !isPrivate
        let legend = TrailsLegend(
            networks: networks,
            shown: shown,
            isMine: mineShown,
            myTrailsSwitch: switches.mineOffered && !isPrivate ? mineShown : nil,
            rats: Rat.known.filter(scene.filters.rats.contains),
            isPrivate: isPrivate
        )
        return TrailsPick(content: .legend(legend), bands: bands(labels: scene.filters.bandLabels, from: scene.bands))
    }

    static func bands(labels: Set<Int>, from bands: [Band]) -> TrailBands? {
        guard !labels.isEmpty else { return nil }
        let known = labels.subtracting([MapFilters.unknownBand])
        let ids = bands.filter { $0.labelMhz.map(known.contains) ?? false }.map(\.id)
        return TrailBands(bandIDs: ids, includesUnknown: labels.contains(MapFilters.unknownBand))
    }
}

extension FilterOptions {
    var trailNetworks: [Operator] {
        operatorGroups.filter { !$0.isOffScreen }.flatMap(\.inline).uniqued(by: \.id)
    }
}
