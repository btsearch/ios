import Foundation
import Observation

@MainActor
@Observable
final class PlannedEMFStore {
    struct Request: Equatable {
        let visible: BBox
        let operatorIDs: Set<Int>
    }

    @ObservationIgnored private var measurements: [PlannedEMFMeasurement] = []
    private(set) var spots: [PlannedEMFSpot] = [] {
        didSet { revision &+= 1 }
    }
    private(set) var revision = 0

    var isLoading: Bool { loader.isLoading }
    var error: Error? { loader.error }
    var drawn: Revised<[PlannedEMFSpot]> { Revised(spots, revision: revision) }

    private let catalog: Catalog
    @ObservationIgnored private let loader: AreaLoader<Set<Int>, [PlannedEMFMeasurement]>
    @ObservationIgnored private var pins: [MapPin] = []
    private var byStation: [Int: [PlannedEMFMeasurement]] = [:]
    @ObservationIgnored private var spotsTask: Task<Void, Never>?

    // The server fetches whole cells of this size anyway
    private static let serverCell = 0.25
    private static let answerLifetime: TimeInterval = 600
    private static let areaLimit = 8

    init(service: TowerbirdService, catalog: Catalog) {
        self.catalog = catalog
        loader = AreaLoader(lifetime: Self.answerLifetime, capacity: Self.areaLimit, grid: { $0.aligned(toGrid: Self.serverCell) }, limit: { _ in TowerbirdService.plannedEMFMaxRows }) { box, operatorIDs in
            let result = try await service.plannedEMF(bbox: box, operatorIDs: operatorIDs)
            return .init(answer: result.rows, rows: result.rows.count, total: result.total)
        }
        loader.onShow = { [weak self] loaded in self?.show(loaded.answer) }
    }

    func update(_ request: Request, after delay: Duration) {
        loader.load(request.visible, query: request.operatorIDs, after: delay)
    }

    func hold() {
        loader.cancel()
    }

    func clear() {
        loader.clear()
        show([])
    }

    func retry() {
        loader.reload()
    }

    func link(to pins: [MapPin]) {
        self.pins = pins
        rebuildSpots()
    }

    func catalogDidChange() {
        rebuildSpots()
    }

    func trimCache() {
        loader.trim()
    }

    func cancelAll() {
        loader.cancel()
        spotsTask?.cancel()
    }

    func spot(_ id: String) -> PlannedEMFSpot? {
        spots.first { $0.id == id }
    }

    func entries(forStationIDs ids: Set<Int>) -> [PlannedEMFMeasurement] {
        let linked = ids.sorted().flatMap { byStation[$0] ?? [] }
        return PlannedEMFMeasurement.ordered(linked) { catalog.brand(forOperatorID: $0) }
    }

    private func show(_ loaded: [PlannedEMFMeasurement]) {
        guard loaded != measurements else { return }
        measurements = loaded
        var linked: [Int: [PlannedEMFMeasurement]] = [:]
        for measurement in loaded {
            if let stationID = measurement.stationId { linked[stationID, default: []].append(measurement) }
        }
        byStation = linked
        rebuildSpots()
    }

    private func rebuildSpots() {
        spotsTask?.cancel()
        guard !measurements.isEmpty else {
            if !spots.isEmpty { spots = [] }
            return
        }
        let measurements = measurements
        let pins = pins
        let lookup = catalog.placeLookup
        spotsTask = Task { [weak self] in
            let rebuilt = await Task.detached(priority: .userInitiated) {
                PlannedEMFSpot.spots(from: measurements, on: pins) { lookup.brand(forOperatorID: $0) }
            }.value
            guard let self, !Task.isCancelled, rebuilt != spots else { return }
            spots = rebuilt
        }
    }
}
