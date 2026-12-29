import Foundation
import os
import Observation

@MainActor
@Observable
final class Catalog {
    private(set) var countries: [Country] = []
    private(set) var operators: [Operator] = []
    private(set) var bands: [Band] = []
    private(set) var regions: [Region] = []
    private(set) var brands: [Brand] = []
    private(set) var settings: SiteSettings?
    private(set) var bandPlans: [String: [Int]] = [:]
    private(set) var structureOwners: [String: [StructureOwner]] = [:]
    private(set) var officialSources: [OfficialSource]?
    private(set) var placeLookup = PlaceLookup()
    @ObservationIgnored private(set) var hasFinishedLoading = false

    private(set) var operatorsByID: [Int: Operator] = [:]
    private(set) var operatorsByPlmn: [String: Operator] = [:]
    private(set) var bandsByID: [Int: Band] = [:]
    private(set) var regionsByID: [Int: Region] = [:]
    private(set) var countriesByCode: [String: Country] = [:]
    private(set) var brandsByID: [Int: Brand] = [:]
    private(set) var operatorBrands: [Int: OperatorBrand] = [:]
    @ObservationIgnored private var planFetches: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var pendingOwners: Set<String> = []
    @ObservationIgnored private var sourcesTask: Task<Void, Never>?
    @ObservationIgnored private var loadObservers: [@MainActor (_ lookupsChanged: Bool) -> Void] = []

    private static let maxAge: TimeInterval = 6 * 3600
    private static let schemaFile = "lookups-schema"
    // Bump when a lookup decodes differently, or devices keep the old shape for up to 6 hours
    private static let schemaVersion = Data("2".utf8)

    private let lookupsLoad = CoalescedTask()
    private let settingsLoad = CoalescedTask()
    private let service: TowerbirdService
    private let disk: DiskCache
    private let decoder: JSONDecoder

    init(server: Server, service: TowerbirdService, auth: AuthManager) {
        self.service = service
        disk = DiskCache(server.storage, .catalog)
        decoder = .api(for: server)
        apply(countries: disk.read("countries"), operators: disk.read("operators"), bands: disk.read("bands"), regions: disk.read("regions"), brands: disk.read("brands"))
        service.api.onMaintenance { [weak self] in await self?.reloadSettings() }
        auth.observeAccount { [weak self] _ in Task { await self?.load(force: true) } }
    }

    var isLoaded: Bool { !operators.isEmpty && !bands.isEmpty }

    func observeLoads(_ observer: @escaping @MainActor (_ lookupsChanged: Bool) -> Void) {
        loadObservers.append(observer)
    }

    // `force` is for a sign-in change, the server answers by who's asking
    func load(force: Bool = false) async {
        await lookupsLoad.run(force: force) { await self.refresh(force: force) }
    }

    private func refresh(force: Bool) async {
        async let settingsLoaded: Void = reloadSettings(force: force)
        async let sourcesLoaded: Void = loadOfficialSources(force: force)
        var lookupsChanged = false
        if force || !isLoaded || countries.isEmpty || !areLookupsFresh {
            lookupsChanged = await fetchLookups()
        }
        await settingsLoaded
        await sourcesLoaded
        hasFinishedLoading = true
        for observer in loadObservers { observer(lookupsChanged) }
    }

    private var areLookupsFresh: Bool {
        disk.read(Self.schemaFile) == Self.schemaVersion && !disk.isStale(Self.schemaFile, maxAge: Self.maxAge)
    }

    private func fetchLookups() async -> Bool {
        let service = self.service
        async let countriesFetch = Self.fetched("countries") { try await service.countriesData() }
        async let operatorsFetch = Self.fetched("operators") { try await service.operatorsData() }
        async let bandsFetch = Self.fetched("bands") { try await service.bandsData() }
        async let regionsFetch = Self.fetched("regions") { try await service.regionsData() }
        async let brandsFetch = Self.fetched("brands") { try await service.brandsData() }
        let (countriesData, operatorsData, bandsData, regionsData, brandsData) = await (countriesFetch, operatorsFetch, bandsFetch, regionsFetch, brandsFetch)
        disk.write(countriesData, as: "countries")
        disk.write(operatorsData, as: "operators")
        disk.write(bandsData, as: "bands")
        disk.write(regionsData, as: "regions")
        disk.write(brandsData, as: "brands")
        let changed = apply(countries: countriesData, operators: operatorsData, bands: bandsData, regions: regionsData, brands: brandsData)
        if ![countriesData, operatorsData, bandsData, regionsData, brandsData].contains(nil) {
            disk.write(Self.schemaVersion, as: Self.schemaFile)
        }
        return changed
    }

    // `/settings` answers even in maintenance
    func reloadSettings(force: Bool = false) async {
        let service = self.service
        await settingsLoad.run(force: force) {
            if let settings = await Self.fetched("settings", service.settings) { self.settings = settings }
        }
    }

    func waitForBandPlan(_ code: String, timeout: Duration) async {
        guard bandPlans[code] == nil else { return }
        _ = await planFetch(for: code).value(waitingAtMost: timeout)
    }

    func ensureBandPlans(for codes: [String]) async {
        let fetches = codes.filter { bandPlans[$0] == nil }.map(planFetch(for:))
        for fetch in fetches { await fetch.value }
    }

    private func planFetch(for code: String) -> Task<Void, Never> {
        if let running = planFetches[code] { return running }
        let service = self.service
        let fetch = Task { [weak self] in
            let ids = await Self.fetched("band plan \(code)") { try await service.bandPlan(countryCode: code).map(\.bandId) }
            guard let self else { return }
            planFetches[code] = nil
            if let ids { bandPlans[code] = ids }
        }
        planFetches[code] = fetch
        return fetch
    }

    private func loadOfficialSources(force: Bool) async {
        guard force || officialSources == nil else { return }
        if let sourcesTask {
            await sourcesTask.value
            return
        }
        let service = self.service
        let task = Task {
            guard let sources = await Self.fetched("official sources", service.officialSources) else { return }
            self.officialSources = sources
            self.rebuildPlaceLookup()
        }
        sourcesTask = task
        await task.value
        sourcesTask = nil
    }

    func ensureStructureOwners(for code: String) async {
        guard structureOwners[code] == nil, !pendingOwners.contains(code) else { return }
        pendingOwners.insert(code)
        defer { pendingOwners.remove(code) }
        if let owners = await Self.fetched("structure owners \(code)", { try await service.structureOwners(countryCode: code) }) {
            structureOwners[code] = owners.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    @discardableResult
    private func apply(countries countriesData: Data?, operators operatorsData: Data?, bands bandsData: Data?, regions regionsData: Data?, brands brandsData: Data?) -> Bool {
        var changed = false
        if let page = decoded(countriesData, as: Page<Country>.self, "countries"), page.data != countries {
            countries = page.data
            countriesByCode = Self.indexed(page.data, by: \.code)
            changed = true
        }
        if let page = decoded(operatorsData, as: Page<Operator>.self, "operators"), page.data != operators {
            operators = page.data
            operatorsByID = Self.indexed(page.data, by: \.id)
            var claims: [String: [Operator]] = [:]
            for info in page.data {
                for plmn in info.allPlmns { claims[plmn, default: []].append(info) }
            }
            operatorsByPlmn = claims.compactMapValues { $0.count == 1 ? $0[0] : nil }
            changed = true
        }
        if let page = decoded(bandsData, as: Page<Band>.self, "bands"), page.data != bands {
            bands = page.data
            bandsByID = Self.indexed(page.data, by: \.id)
            changed = true
        }
        if let page = decoded(regionsData, as: Page<Region>.self, "regions") {
            let sorted = page.data.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            if sorted != regions {
                regions = sorted
                regionsByID = Self.indexed(page.data, by: \.id)
                changed = true
            }
        }
        if let page = decoded(brandsData, as: Page<Brand>.self, "brands"), page.data != brands {
            brands = page.data
            brandsByID = Self.indexed(page.data, by: \.id)
            changed = true
        }
        guard changed else { return false }
        rebuildOperatorBrands()
        rebuildPlaceLookup()
        return true
    }

    private static func fetched<Value>(_ what: String, _ fetch: () async throws -> Value) async -> Value? {
        do {
            return try await fetch()
        } catch {
            Logger.catalog.error("Couldn't load \(what): \(error.localizedDescription)")
            return nil
        }
    }

    private func decoded<Value: Decodable>(_ data: Data?, as type: Value.Type, _ what: String) -> Value? {
        guard let data else { return nil }
        do {
            return try decoder.decode(type, from: data)
        } catch {
            Logger.catalog.error("Couldn't read \(what): \(String(describing: error))")
            return nil
        }
    }

    private func rebuildPlaceLookup() {
        placeLookup = PlaceLookup(brands: operatorBrands, regions: regionsByID, sources: officialSources ?? [])
    }

    private static func indexed<Key: Hashable, Item>(_ items: [Item], by key: (Item) -> Key) -> [Key: Item] {
        Dictionary(items.map { (key($0), $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func rebuildOperatorBrands() {
        var result: [Int: OperatorBrand] = [:]
        for info in operators {
            result[info.id] = OperatorBrand(info, brand: info.brandId.flatMap { brandsByID[$0] })
        }
        operatorBrands = result
    }
}
