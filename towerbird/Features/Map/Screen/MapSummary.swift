import SwiftUI

struct MapSummary: Equatable {
    var shown: Int
    var total: Int?
    var countsLocations = true
    var isLoading: Bool
    var errorMessage: String?
    var source: MapFilters.Source = .database
    var registerName = Catalog.unnamedRegister
    var links: Int?
    var linksTruncated = false
    var plannedEMFLoading = false
    var plannedEMFFailed = false
    var estimatedSitesFailed = false

    var isTruncated: Bool { (total ?? 0) > shown }
    var isEmpty: Bool { !countsLocations && (links ?? 0) == 0 && !offersRetry }
    var layersFailed: Bool { plannedEMFFailed || estimatedSitesFailed }
    var offersRetry: Bool { errorMessage != nil || layersFailed }
    var showsSpinner: Bool { !offersRetry && (isLoading ? shown > 0 : plannedEMFLoading) }

    static var plannedEMFFailure: String { String(localized: "Couldn't load planned EMF") }
    static var estimatedSitesFailure: String { String(localized: "Couldn't load estimated stations") }

    var layerFailures: String {
        .gapJoined(plannedEMFFailed ? Self.plannedEMFFailure : nil, estimatedSitesFailed ? Self.estimatedSitesFailure : nil)
    }

    var hint: LocalizedStringKey {
        if offersRetry { return "Tries again." }
        return isTruncated ? "Opens filters. Zoom in to see every location." : "Opens filters."
    }
}
