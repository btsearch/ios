import MapKit
import Observation
import os

@MainActor
@Observable
final class MapPinStore {
    private(set) var pins: [MapPin] = []
    private(set) var countInView: Int?
    private(set) var isHolding = false

    @ObservationIgnored var onPinsChange: (() -> Void)?
    @ObservationIgnored var onPinsSet: (() -> Void)?
    @ObservationIgnored var onOpenPin: ((MapPin) -> Void)?
    @ObservationIgnored var isStillOpen: (MapSelection) -> Bool = { _ in false }
    @ObservationIgnored private var region: MKCoordinateRegion?
    @ObservationIgnored private var openPinsTask: Task<Void, Never>?

    private let catalog: Catalog
    private let records: RecordCache
    @ObservationIgnored private let loader: AreaLoader<MapPinsQuery, [MapPin]>

    private static let areaLimit = 6

    init(service: TowerbirdService, catalog: Catalog, records: RecordCache) {
        self.catalog = catalog
        self.records = records
        loader = AreaLoader(capacity: Self.areaLimit, limit: \.limit, serves: { $1.isServed(by: $0) }) { box, query in
            try await query.fetch(in: box, service: service, lookup: catalog.placeLookup)
        }
        loader.onShow = { [weak self] loaded in self?.replace(with: loaded.answer) }
    }

    var total: Int? { loader.shown?.total }
    var isLoading: Bool { loader.isLoading }
    var error: Error? { loader.error }
    var isRefused: Bool { loader.isRefused }

    func regionDidChange(_ region: MKCoordinateRegion) {
        self.region = region
        updateCount()
    }

    func load(_ query: MapPinsQuery?, in region: MKCoordinateRegion, zoom: Double, after delay: Duration, force: Bool) {
        isHolding = false
        guard let query else {
            loader.cancel()
            return
        }
        loader.load(BBox(region: region), query: query, zoom: zoom, after: delay, force: force)
    }

    func hold() {
        loader.cancel()
        isHolding = true
    }

    func showOnly(_ open: [MapSelection]) {
        isHolding = false
        loader.clear()
        replace(with: pins.filter { open.contains($0.id) })
    }

    func loadOpen(_ open: [MapSelection], includingShown: Bool) {
        openPinsTask?.cancel()
        let wanted = open.filter { id in includingShown || !pins.contains { $0.id == id } }
        guard !wanted.isEmpty else { return }
        openPinsTask = Task { [weak self] in
            for id in wanted { await self?.loadOpenPin(id) }
        }
    }

    func forget() {
        loader.forget()
    }

    func trimCache() {
        loader.trim()
    }

    func cancelAll() {
        loader.cancel()
        openPinsTask?.cancel()
    }

    private func loadOpenPin(_ id: MapSelection) async {
        do {
            guard let pin = try await records.pin(of: id, lookup: catalog.placeLookup), isStillOpen(id) else { return }
            replace(with: pins.filter { $0.id != id } + [pin])
            onOpenPin?(pin)
        } catch is CancellationError {
            return
        } catch {
            Logger.map.error("Pin of an open station not loaded: \(error.localizedDescription)")
        }
    }

    private func replace(with next: [MapPin]) {
        if next != pins {
            pins = next
            onPinsChange?()
        }
        updateCount()
        onPinsSet?()
    }

    private func updateCount() {
        let count = loader.shown?.isComplete == true ? region.map(BBox.init).map { box in pins.count { box.contains($0.coordinate) } } : nil
        if count != countInView { countInView = count }
    }
}
