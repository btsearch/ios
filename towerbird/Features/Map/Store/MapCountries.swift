import MapKit
import Observation
import os

@MainActor
@Observable
final class MapCountries {
    private(set) var inView: [Country] = []
    private(set) var registerBandLabels: [OfficialBandLabel]?

    @ObservationIgnored private var bandLabelsTask: Task<Void, Never>?
    @ObservationIgnored private var bandLabelsFailed = false
    @ObservationIgnored private var bandPlansTask: Task<Void, Never>?

    private let service: TowerbirdService
    private let catalog: Catalog
    private let shared: SharedFilterState
    private let lookup: CountryLookup

    init(service: TowerbirdService, catalog: Catalog, shared: SharedFilterState) {
        self.service = service
        self.catalog = catalog
        self.shared = shared
        lookup = CountryLookup(service: service, catalog: catalog)
    }

    var onAnswer: (() -> Void)? {
        get { lookup.onAnswer }
        set { lookup.onAnswer = newValue }
    }

    var hasRegister: Bool { inView.contains(where: \.hasRegister) }
    var registerName: String {
        catalog.registerName(inCountries: inView.filter(\.hasRegister).map(\.code))
    }

    var isLookupPending: Bool { lookup.isPending }
    var lookupError: Error? { lookup.error }
    var hasFailedLoads: Bool { lookup.error != nil || bandLabelsFailed }

    func knowsRegisterCoverage(of region: MKCoordinateRegion?) -> Bool {
        lookup.knowsRegisterCoverage(of: region)
    }

    func lookUp(_ region: MKCoordinateRegion) {
        lookup.lookUp(region)
    }

    func update(in region: MKCoordinateRegion?, pins: [MapPin]) -> Bool {
        let onMap = codesOnMap(in: region, pins: pins)
        if onMap != shared.countriesOnMap {
            shared.countriesOnMap = onMap
            bandPlansTask?.cancel()
            bandPlansTask = Task { [catalog] in await catalog.ensureBandPlans(for: onMap) }
        }
        let shown = lookup.countries(in: region)
        guard shown != inView else { return false }
        inView = shown
        if hasRegister { loadBandLabels() }
        return true
    }

    func catalogDidLoad() {
        if hasRegister { loadBandLabels() }
    }

    func retryBandLabels() {
        if bandLabelsFailed { loadBandLabels() }
    }

    func cancel() {
        lookup.cancel()
        bandLabelsTask?.cancel()
        bandPlansTask?.cancel()
    }

    private func codesOnMap(in region: MKCoordinateRegion?, pins: [MapPin]) -> [String] {
        var codes = lookup.countryCodes(in: region)
        codes.formUnion(pins.compactMap(\.countryCode))

        var first: String?
        if let center = region?.center {
            let nearest = pins.filter { $0.countryCode != nil }.min { lhs, rhs in
                Geodesy.planarDistanceSquared(lhs.coordinate, center) < Geodesy.planarDistanceSquared(rhs.coordinate, center)
            }
            first = nearest?.countryCode
        }
        return codes.sorted { lhs, rhs in
            if lhs == first { return true }
            if rhs == first { return false }
            return Country.precedes(lhs, rhs)
        }
    }

    private func loadBandLabels() {
        guard registerBandLabels == nil, bandLabelsTask == nil else { return }
        bandLabelsFailed = false
        bandLabelsTask = Task { [weak self] in
            guard let self else { return }
            defer { bandLabelsTask = nil }
            do {
                registerBandLabels = try await service.officialBandLabels()
            } catch {
                bandLabelsFailed = true
                Logger.map.error("Register band labels not loaded: \(error.localizedDescription)")
            }
        }
    }
}
