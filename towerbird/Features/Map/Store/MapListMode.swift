import CoreLocation
import Observation
import os

@MainActor
@Observable
final class MapListMode {
    struct Shown: Equatable {
        let id: String
        let name: String
    }

    enum KnownCoordinates {
        case unknown
        case placesHaveNone
        case known([CLLocationCoordinate2D])

        init(_ coordinates: [CLLocationCoordinate2D]?) {
            if let coordinates {
                self = coordinates.isEmpty ? .placesHaveNone : .known(coordinates)
            } else {
                self = .unknown
            }
        }
    }

    private(set) var shown: Shown?
    private(set) var itemsError: String?
    var filters = MapFilters()

    @ObservationIgnored private var itemsTask: Task<Void, Never>?
    @ObservationIgnored private var fitTask: Task<Void, Never>?

    private let service: TowerbirdService
    private let lists: ListsStore

    private static let everywhere = BBox(west: -180, south: -90, east: 180, north: 90)

    init(service: TowerbirdService, lists: ListsStore) {
        self.service = service
        self.lists = lists
    }

    func show(_ list: UserList) {
        guard shown?.id != list.id else { return }
        shown = Shown(id: list.id, name: list.name)
        loadItems(list.id)
    }

    func exit() -> Bool {
        guard shown != nil else { return false }
        cancel()
        shown = nil
        itemsError = nil
        return true
    }

    func reloadItems() {
        guard let id = shown?.id else { return }
        loadItems(id)
    }

    func retry() {
        if itemsError != nil { reloadItems() }
    }

    func itemsDidChange(_ id: String) -> Bool {
        guard shown?.id == id else { return false }
        if lists.itemIDs[id] == nil { loadItems(id) }
        return true
    }

    func frame(_ list: UserList, coordinates known: KnownCoordinates, after delay: Duration, fit: @escaping ([CLLocationCoordinate2D]) -> Void) {
        fitTask?.cancel()
        fitTask = Task { [weak self] in
            guard let self else { return }
            let deadline = ContinuousClock.now + delay
            let coordinates = await coordinates(of: list.id, known: known)
            if delay > .zero { try? await Task.sleep(until: deadline, clock: .continuous) }
            guard shown?.id == list.id, !coordinates.isEmpty, !Task.isCancelled else { return }
            fit(coordinates)
        }
    }

    func cancel() {
        itemsTask?.cancel()
        fitTask?.cancel()
    }

    private func loadItems(_ id: String) {
        itemsTask?.cancel()
        itemsError = nil
        itemsTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await lists.loadItemIDs(of: id)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, shown?.id == id else { return }
                itemsError = error.localizedDescription
            }
        }
    }

    private func coordinates(of id: String, known: KnownCoordinates) async -> [CLLocationCoordinate2D] {
        switch known {
        case let .known(coordinates):
            return coordinates
        case .unknown:
            let places = await placeCoordinates(of: id)
            if !places.isEmpty { return places }
        case .placesHaveNone:
            break
        }
        return await linkCoordinates(of: id)
    }

    private func placeCoordinates(of id: String) async -> [CLLocationCoordinate2D] {
        let service = service
        let everyStatus = MapFilters(statuses: [])
        async let locations = service.mapLocations(bbox: Self.everywhere, filters: everyStatus, bandIDs: [], listID: id)
        async let sites = service.registerLocations(bbox: Self.everywhere, filters: MapFilters(), includeSectors: false, listID: id)
        var coordinates: [CLLocationCoordinate2D] = []
        do {
            coordinates += try await locations.data.map(\.coordinate)
        } catch {
            Logger.map.error("List stations not framed: \(error.localizedDescription)")
        }
        do {
            coordinates += try await sites.data.map(\.coordinate)
        } catch {
            Logger.map.error("List sites not framed: \(error.localizedDescription)")
        }
        return coordinates
    }

    private func linkCoordinates(of id: String) async -> [CLLocationCoordinate2D] {
        do {
            return try await service.listMicrowaveLinks(listID: id).flatMap { [$0.tx.coordinate, $0.rx.coordinate] }
        } catch {
            Logger.map.error("List links not framed: \(error.localizedDescription)")
            return []
        }
    }
}
