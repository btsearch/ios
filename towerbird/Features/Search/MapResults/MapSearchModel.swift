import CoreLocation
import MapKit
import Observation
import os

// BTSearch's geocoder is first-party only, so places come from MapKit
@MainActor
@Observable
final class MapSearchModel: NSObject {
    struct CoordinateResult {
        let coordinate: CLLocationCoordinate2D
        private(set) var placeName: String?

        init(_ coordinate: CLLocationCoordinate2D, keepingNameOf previous: CoordinateResult?) {
            self.coordinate = coordinate
            placeName = previous.flatMap { $0.coordinate.isSame(as: coordinate) ? $0.placeName : nil }
        }

        mutating func name(_ name: String?, foundAt point: CLLocationCoordinate2D) {
            guard coordinate.isSame(as: point) else { return }
            placeName = name
        }
    }

    private(set) var coordinates: CoordinateResult?
    private(set) var places: [MKLocalSearchCompletion] = []
    private(set) var stations: [Station] = []
    private(set) var stationTotal: Int?
    private(set) var permits: [OfficialSite] = []
    private(set) var links: [MicrowaveLink] = []
    private(set) var isSearching = false
    private(set) var errorMessage: String?
    private(set) var matchedText = ""

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var searchedQuery: String?
    @ObservationIgnored private var searchedSource: MapFilters.Source?
    private let completer = MKLocalSearchCompleter()
    private let field: SearchFieldModel
    private let service: TowerbirdService
    private let catalog: Catalog
    private let mapRegion: @MainActor () -> MKCoordinateRegion
    nonisolated(unsafe) private static let coordinatePattern = #/([+-]?\d+\.\d+)[,\s]+\s*([+-]?\d+\.\d+)/#

    private static let linkResultsLimit = 20
    private static let placeResultsLimit = 5
    private static let completerSpanScale = 4.0
    private static let completerMaxSpan = MKCoordinateSpan(latitudeDelta: 12, longitudeDelta: 16)

    init(field: SearchFieldModel, catalog: Catalog, service: TowerbirdService, mapRegion: @escaping @MainActor () -> MKCoordinateRegion) {
        self.field = field
        self.catalog = catalog
        self.service = service
        self.mapRegion = mapRegion
        super.init()
        completer.resultTypes = [.address, .pointOfInterest]
        completer.delegate = self
        field.observeChanges { [weak self] change in self?.fieldDidChange(change) }
    }

    var hasResults: Bool { coordinates != nil || !places.isEmpty || !stations.isEmpty || !permits.isEmpty || !links.isEmpty }

    func searchAgainIfSourceChanged() {
        guard searchedSource != field.source else { return }
        scheduleSearch()
    }

    private func fieldDidChange(_ change: SearchFieldChange) {
        switch change {
        case .edited:
            guard field.query != searchedQuery else { return }
            scheduleSearch()
        case .submitted:
            guard field.query != searchedQuery || isSearching || errorMessage != nil else { return }
            scheduleSearch(after: .zero)
        case .surfaceChanged:
            scheduleSearch()
        }
    }

    private func scheduleSearch(after delay: Duration = InputPause.typing) {
        task?.cancel()
        let query = field.query
        let freeText = SearchQuery.freeText(in: query)
        let source = field.source
        searchedQuery = query
        searchedSource = source
        guard field.surface == .map, !query.isEmpty else {
            reset()
            return
        }
        isSearching = true
        errorMessage = nil
        task = Task { [weak self] in
            if delay > .zero { try? await Task.sleep(for: delay) }
            guard !Task.isCancelled else { return }
            await self?.run(query, freeText: freeText, source: source)
        }
    }

    private func reset() {
        coordinates = nil
        places = []
        clearResults()
        errorMessage = nil
        isSearching = false
        completer.cancel()
    }

    private func clearResults() {
        stations = []
        stationTotal = nil
        permits = []
        links = []
    }

    private func run(_ query: String, freeText: String, source: MapFilters.Source) async {
        let region = mapRegion()
        let span = MKCoordinateSpan(
            latitudeDelta: min(region.span.latitudeDelta * Self.completerSpanScale, Self.completerMaxSpan.latitudeDelta),
            longitudeDelta: min(region.span.longitudeDelta * Self.completerSpanScale, Self.completerMaxSpan.longitudeDelta)
        )
        completer.region = MKCoordinateRegion(center: region.center, span: span)
        let placeText = freeText.split(separator: " ").filter { !$0.contains(":") }.joined(separator: " ")

        let previous = coordinates
        coordinates = Self.parseCoordinates(query, within: allowedBounds).map { CoordinateResult($0, keepingNameOf: previous) }
        if placeText.count >= SearchQuery.minimumTextLength, coordinates == nil {
            completer.queryFragment = placeText
        } else {
            completer.cancel()
            places = []
        }

        do {
            switch source {
            case .database:
                let page = try await service.search(query)
                guard !Task.isCancelled else { return }
                stations = page.data
                stationTotal = page.paging?.total
                permits = []
                links = []
            case .register:
                let found = try await registerResults(query)
                guard !Task.isCancelled else { return }
                permits = found.sites
                links = Self.linkHits(found.links)
                stations = []
                stationTotal = nil
            }
            matchedText = freeText
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch let APIError.http(status, _, _) where status == 400 {
            guard !Task.isCancelled else { return }
            clearResults()
            errorMessage = String(localized: "The query has an error. Check the filters you typed.")
        } catch {
            guard !Task.isCancelled else { return }
            clearResults()
            errorMessage = error.localizedDescription
        }
        isSearching = false
        await nameCoordinates()
    }

    private func registerResults(_ query: String) async throws -> (sites: [OfficialSite], links: [MicrowaveLink]) {
        async let sitesRequest = service.searchRegister(query)
        async let linksRequest = service.searchMicrowaveLinks(query)
        let sites = try await sitesRequest
        do {
            return (sites, try await linksRequest)
        } catch {
            guard !sites.isEmpty, !(error is CancellationError) else { throw error }
            Logger.search.error("Microwave link search failed, showing sites only: \(error.localizedDescription)")
            return (sites, [])
        }
    }

    private func nameCoordinates() async {
        guard let coordinate = coordinates?.coordinate, coordinates?.placeName == nil else { return }
        let name = await Self.placeName(at: coordinate)
        guard !Task.isCancelled else { return }
        coordinates?.name(name, foundAt: coordinate)
    }

    static func parseCoordinates(_ text: String, within bounds: BBox?) -> CLLocationCoordinate2D? {
        guard let match = text.firstMatch(of: coordinatePattern), let latitude = Double(match.1), let longitude = Double(match.2) else { return nil }
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        if let bounds, !bounds.contains(coordinate) { return nil }
        return coordinate
    }

    private var allowedBounds: BBox? {
        let countries = catalog.countries
        let views = countries.compactMap(\.defaultView)
        guard views.count == countries.count, let bounds = BBox.enclosing(views) else { return nil }
        return bounds.east - bounds.west < 360 ? bounds : nil
    }

    static func linkHits(_ links: [MicrowaveLink]) -> [MicrowaveLink] {
        var seenPermits: Set<String> = []
        let unique = links.filter { seenPermits.insert($0.permit.number ?? "link:\($0.id)").inserted }
        let sorted = unique.sorted { lhs, rhs in
            let order = (lhs.permit.number ?? "").localizedCompare(rhs.permit.number ?? "")
            return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
        }
        return Array(sorted.prefix(Self.linkResultsLimit))
    }

    private static func placeName(at coordinate: CLLocationCoordinate2D) async -> String? {
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
        guard let placemark = placemarks?.first else { return nil }
        return String.commaJoined(placemark.name, placemark.locality)
    }

    func resolve(_ completion: MKLocalSearchCompletion) async throws -> CLLocationCoordinate2D {
        try await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start().boundingRegion.center
    }
}

extension MapSearchModel: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        MainActor.assumeIsolated {
            places = Array(completer.results.prefix(Self.placeResultsLimit))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        MainActor.assumeIsolated {
            places = []
        }
    }
}
