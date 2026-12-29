import CoreLocation
import Observation

@MainActor
@Observable
final class StationsList {
    enum TextSource {
        case mapQuery, typed
    }

    private struct Failure {
        let query: StationsQuery
        let message: String
    }

    let textSource: TextSource
    let pager = CursorPager<Station>()
    var textSort = StationSort.relevance
    var isShowingFilters = false
    private(set) var loadedQuery: StationsQuery?
    private(set) var isLoading = false
    private var failure: Failure?
    @ObservationIgnored private var latestLoad = 0
    private let service: TowerbirdService

    init(service: TowerbirdService, textSource: TextSource) {
        self.service = service
        self.textSource = textSource
    }

    var stations: [Station] { pager.items ?? [] }

    var loadedAt: CLLocation? {
        loadedQuery?.coordinate.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
    }

    func errorMessage(for wanted: StationsQuery?) -> String? {
        guard let failure, failure.query == wanted else { return nil }
        return failure.message
    }

    @discardableResult
    func load(_ query: StationsQuery) async -> String? {
        latestLoad += 1
        let request = latestLoad
        let service = service
        isLoading = true
        let isShown = await pager.load { cursor in try await service.stations(query, cursor: cursor) }
        guard request == latestLoad else { return nil }
        isLoading = false
        if isShown {
            loadedQuery = query
            failure = nil
            return nil
        }
        guard !Task.isCancelled, let message = pager.errorMessage else { return nil }
        failure = Failure(query: query, message: message)
        return message
    }

    func adopt(_ other: StationsList) {
        latestLoad += 1
        isLoading = false
        pager.adopt(other.pager)
        loadedQuery = other.loadedQuery
        failure = nil
    }
}
