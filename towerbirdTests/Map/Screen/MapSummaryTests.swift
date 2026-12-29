import SwiftUI
import Testing
@testable import towerbird

@MainActor
struct MapSummaryTests {
    @Test func theLabelSpinsOnlyWhileItAlreadyShowsCounts() {
        #expect(MapSummary(shown: 12, isLoading: true).showsSpinner)
        #expect(!MapSummary(shown: 0, isLoading: true).showsSpinner, "the headline has its own spinner")
        #expect(MapSummary(shown: 12, isLoading: false, plannedEMFLoading: true).showsSpinner)
        #expect(!MapSummary(shown: 12, isLoading: false).showsSpinner)
    }

    @Test func aFailureShowsRetryInsteadOfTheSpinner() {
        #expect(!MapSummary(shown: 12, isLoading: true, errorMessage: "Offline").showsSpinner)
        #expect(!MapSummary(shown: 12, isLoading: false, plannedEMFLoading: true, plannedEMFFailed: true).showsSpinner)
    }

    @Test func aFailedMeasurementLayerJoinsTheOtherFailures() {
        let summary = MapSummary(shown: 12, isLoading: false, plannedEMFFailed: true, estimatedSitesFailed: true)

        #expect(summary.offersRetry)
        #expect(summary.layerFailures == MapSummary.plannedEMFFailure + "\u{2003}" + MapSummary.estimatedSitesFailure)
        #expect(MapSummary(shown: 12, isLoading: false, estimatedSitesFailed: true).hint == "Tries again.")
    }

    @Test func withoutStationsTheLabelStaysOnlyForLinksAndFailures() {
        #expect(MapSummary(shown: 1, countsLocations: false, isLoading: false).isEmpty)
        #expect(!MapSummary(shown: 0, countsLocations: false, isLoading: false, links: 27).isEmpty)
        #expect(!MapSummary(shown: 0, countsLocations: false, isLoading: false, plannedEMFFailed: true).isEmpty)
        #expect(!MapSummary(shown: 0, isLoading: false).isEmpty)
    }

    @Test func theHintSaysWhatATapDoes() {
        let truncated = MapSummary(shown: 1500, total: 4000, isLoading: false)
        let complete = MapSummary(shown: 12, total: 12, isLoading: false)

        #expect(MapSummary(shown: 12, isLoading: false, errorMessage: "Offline").hint == "Tries again.")
        #expect(truncated.hint == "Opens filters. Zoom in to see every location.")
        #expect(complete.hint == "Opens filters.")
    }
}
