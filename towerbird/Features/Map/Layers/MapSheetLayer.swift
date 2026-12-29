import Foundation

enum MapSheetLayer: CaseIterable, Identifiable {
    case stations, azimuths, microwaveLinks, plannedEMF, trails, estimatedStations

    var id: Self { self }

    var title: String {
        switch self {
        case .stations: String(localized: "Stations")
        case .azimuths: String(localized: "Azimuths")
        case .microwaveLinks: String(localized: "Microwave links")
        case .plannedEMF: String(localized: "Planned EMF")
        case .trails: String(localized: "Trails")
        case .estimatedStations: String(localized: "Estimated stations")
        }
    }

    var summary: String {
        switch self {
        case .stations: String(localized: "Base stations from BTSearch")
        case .azimuths: String(localized: "Antenna directions")
        case .microwaveLinks: String(localized: "Between stations")
        case .plannedEMF: String(localized: "Upcoming measurements")
        case .trails: String(localized: "Measured signal")
        case .estimatedStations: String(localized: "Calculated from measurements")
        }
    }

    var symbol: LayerSymbol {
        switch self {
        case .stations: .system("antenna.radiowaves.left.and.right")
        case .azimuths: .wedge
        case .microwaveLinks: .link
        case .plannedEMF: .system("dot.square")
        case .trails: .system("point.bottomleft.forward.to.point.topright.scurvepath")
        case .estimatedStations: .system("dot.radiowaves.left.and.right")
        }
    }

    var mapLayer: MapLayer? {
        switch self {
        case .azimuths: .azimuths
        case .microwaveLinks: .microwaveLinks
        case .plannedEMF: .plannedEMF
        case .stations, .trails, .estimatedStations: nil
        }
    }
}
