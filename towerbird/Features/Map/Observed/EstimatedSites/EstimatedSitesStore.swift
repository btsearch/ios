import Foundation
import Observation

@MainActor
@Observable
final class EstimatedSitesStore {
    typealias Fetch = @MainActor (BBox) async throws -> EstimatedSitesPage

    private struct Query: Hashable {}

    private typealias Loader = AreaLoader<Query, EstimatedSitesPage>

    private(set) var rings: [EstimatedRing] = [] {
        didSet { revision &+= 1 }
    }
    private(set) var revision = 0

    var drawn: Revised<[EstimatedRing]> { Revised(rings, revision: revision) }
    var isLoading: Bool { everyone.isLoading || mine.isLoading }
    var isFailed: Bool { everyone.error != nil || mine.error != nil }
    var overflow: EstimatedSitesOverflow? {
        isFailed ? nil : EstimatedSitesOverflow([everyone.shown?.answer, mine.shown?.answer])
    }

    var openStation: EstimatedStation? {
        didSet { if openStation != oldValue { updateCircle() } }
    }
    private(set) var circle: EstimatedCircle?

    @ObservationIgnored private(set) var covered: [EstimatedSite] = []
    @ObservationIgnored var onCoveredChange: (() -> Void)?
    @ObservationIgnored var onHeldChange: (() -> Void)?
    @ObservationIgnored var onOwnDataRefused: (() -> Void)?
    private var loaded: [EstimatedSite] = []
    private var held: [EstimatedSite] = []
    @ObservationIgnored private var heldID: Int?
    @ObservationIgnored private var coveredID: Int?
    @ObservationIgnored private var filter = EstimatedSiteFilter()
    @ObservationIgnored private let catalog: Catalog
    @ObservationIgnored private let everyone: Loader
    @ObservationIgnored private let mine: Loader

    convenience init(service: TowerbirdService, catalog: Catalog) {
        self.init(catalog: catalog) { try await service.observedSites(bbox: $0) } mine: { try await service.myObservedSites(bbox: $0) }
    }

    init(catalog: Catalog, everyone: @escaping Fetch, mine: @escaping Fetch) {
        self.catalog = catalog
        self.everyone = EstimatedSitesStore.loader(everyone)
        self.mine = EstimatedSitesStore.loader(mine)
        self.everyone.onShow = { [weak self] _ in self?.merge() }
        self.mine.onShow = { [weak self] _ in self?.merge() }
        self.mine.onFail = { [weak self] error in self?.ownListFailed(error) }
    }

    func update(_ visible: BBox, includesMine: Bool, after delay: Duration) {
        everyone.load(visible, query: Query(), after: delay)
        if includesMine {
            mine.load(visible, query: Query(), after: delay)
        } else {
            dropMine()
        }
    }

    func clear() {
        everyone.clear()
        mine.clear()
        heldID = nil
        setHeld([])
        setCovered([])
        merge()
    }

    func accountDidChange() {
        setHeld(held.compactMap(everyonesVersion))
        setCovered(covered.compactMap(everyonesVersion))
        mine.forget()
        mine.clear()
        merge()
        // `setHeld` reported while the own sites were still in the loaded list, so report again
        onHeldChange?()
    }

    private func everyonesVersion(of site: EstimatedSite) -> EstimatedSite? {
        site.isMine ? everyone.shown?.answer.sites.first { $0.id == site.id } : site
    }

    func retry() {
        if everyone.error != nil { everyone.reload() }
        if mine.error != nil { mine.reload() }
    }

    func setFilter(_ filter: EstimatedSiteFilter) {
        guard filter != self.filter else { return }
        self.filter = filter
        regroup()
    }

    func catalogDidChange() {
        rebuild()
    }

    func site(_ id: Int) -> EstimatedSite? {
        loaded.first { $0.id == id } ?? kept.first { $0.id == id }
    }

    func point(ofSite id: Int) -> EstimatedPoint? {
        sites(atPlaceOf: id).point(ofSite: id)
    }

    func hold(_ id: Int) {
        guard heldID != id else { return }
        heldID = id
        openStation = nil
        setHeld(sites(atPlaceOf: id))
        rebuild()
    }

    func release() {
        guard heldID != nil else { return }
        heldID = nil
        openStation = nil
        setHeld([])
        rebuild()
    }

    func cover(_ id: Int?) {
        coveredID = id
        guard !covered.contains(where: { $0.id == id }) else { return }
        setCovered(sites(atPlaceOf: id))
        rebuild()
    }

    func cover(_ station: EstimatedStation) {
        coveredID = station.id
        setCovered(sites(atPlaceOf: station.id, besides: station.sites))
        rebuild()
    }

    func trimCache() {
        everyone.trim()
        mine.trim()
    }

    func cancelAll() {
        everyone.cancel()
        mine.cancel()
    }

    private static func loader(_ fetch: @escaping Fetch) -> Loader {
        Loader(limit: { _ in TowerbirdService.observedSitesLimit }) { box, _ in
            let page = try await fetch(box)
            return .init(answer: page, rows: page.returned, total: page.total)
        }
    }

    private func dropMine() {
        guard mine.shown != nil || mine.error != nil || mine.isLoading else { return }
        mine.clear()
        merge()
    }

    private func ownListFailed(_ error: Error) {
        guard let error = error as? APIError else { return }
        if case .http(status: 403, code: _, message: _) = error {
            dropMine()
            onOwnDataRefused?()
        } else if error.isUnauthorized {
            dropMine()
        }
    }

    private func merge() {
        let merged = EstimatedSite.merged(mine: mine.shown?.answer.sites ?? [], everyone: everyone.shown?.answer.sites ?? [])
        if merged != loaded { loaded = merged }
        regroup()
    }

    private func regroup() {
        setHeld(sites(atPlaceOf: heldID))
        setCovered(sites(atPlaceOf: coveredID))
        rebuild()
    }

    private var kept: [EstimatedSite] { held + covered }

    private func sites(atPlaceOf id: Int?, besides others: [EstimatedSite] = []) -> [EstimatedSite] {
        let open = kept + others
        let known = loaded + open.filter { site in !loaded.contains { $0.id == site.id } }
        guard let picked = known.first(where: { $0.id == id }) else { return [] }
        let there = known.filter { $0.coordinate.isSame(as: picked.coordinate) }.uniqued(by: \.id)
        let openIDs = Set(open.map(\.id)).union([picked.id])
        let operatorIDs = Set(there.filter { openIDs.contains($0.id) || filter.matches($0) }.map(\.operatorId))
        return there.filter { operatorIDs.contains($0.operatorId) }.sorted { $0.id < $1.id }
    }

    private func setHeld(_ sites: [EstimatedSite]) {
        guard sites != held else { return }
        held = sites
        onHeldChange?()
    }

    private func setCovered(_ sites: [EstimatedSite]) {
        guard sites != covered else { return }
        covered = sites
        onCoveredChange?()
    }

    private func rebuild() {
        let next = filter.drawn(loaded, keeping: kept).estimatedPoints().map { EstimatedRing($0, brand: catalog.brand(forOperatorID:)) }
        if next != rings { rings = next }
        updateCircle()
    }

    private func updateCircle() {
        let station = openStation ?? heldID.flatMap(held.point(ofSite:))?.lead
        let next = station.flatMap { EstimatedCircle($0, brand: catalog.brand(forOperatorID:)) }
        if next != circle { circle = next }
    }
}
