import MapKit
import Observation

@MainActor
@Observable
final class CountryLookup {
    private(set) var error: Error?

    @ObservationIgnored var onAnswer: (() -> Void)?
    @ObservationIgnored private var answered: (box: BBox, codes: Set<String>)?
    @ObservationIgnored private var pendingBox: BBox?
    @ObservationIgnored private var wantedView: BBox?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var cache = RecentCache<BBox, Set<String>>(lifetime: CountryLookup.lifetime, capacity: CountryLookup.capacity)

    private let catalog: Catalog
    private let fetchCodes: @Sendable (BBox) async throws -> Set<String>

    private static let lifetime: TimeInterval = 300
    private static let capacity = 64
    private static let viewDivisions = 64.0
    private static let lookupDivisions = 4.0
    private static let lookupMargin = 0.2
    private static let countryMargin = 1.0

    convenience init(service: TowerbirdService, catalog: Catalog) {
        self.init(catalog: catalog) { box in Set(try await service.regions(in: box).compactMap(\.countryCode)) }
    }

    init(catalog: Catalog, fetchCodes: @escaping @Sendable (BBox) async throws -> Set<String>) {
        self.catalog = catalog
        self.fetchCodes = fetchCodes
    }

    var isPending: Bool { pendingBox != nil }

    func countryCodes(in region: MKCoordinateRegion?) -> Set<String> {
        if let soleCountry { return [soleCountry.code] }
        guard let answered else { return [] }
        guard let region else { return answered.codes }
        let box = Self.viewBox(region)
        return answered.codes.filter { code in
            catalog.country(code).map { !Self.isClear(box, of: $0) } ?? true
        }
    }

    func countries(in region: MKCoordinateRegion?) -> [Country] {
        let codes = countryCodes(in: region)
        return catalog.countries.filter { codes.contains($0.code) }
    }

    func knowsRegisterCoverage(of region: MKCoordinateRegion?) -> Bool {
        let known = catalog.countries
        guard !known.isEmpty else { return catalog.hasFinishedLoading || catalog.isLoaded }
        guard let region else { return false }
        if soleCountry != nil { return true }
        let view = Self.viewBox(region)
        if let answered, [Self.lookupBox(region), view].contains(answered.box) { return true }
        return known.allSatisfy { !$0.hasRegister || Self.isClear(view, of: $0) }
    }

    func lookUp(_ region: MKCoordinateRegion) {
        guard soleCountry == nil else {
            cancel()
            return
        }
        let box = Self.lookupBox(region)
        let view = Self.viewBox(region)
        wantedView = view
        if let known = knownAnswer(box: box, view: view) {
            cancel()
            answered = known
            return
        }
        let asked = cache.value(for: box) == nil ? box : view
        guard asked != pendingBox else { return }
        task?.cancel()
        pendingBox = asked
        error = nil
        task = Task { [weak self, fetchCodes] in
            try? await Task.sleep(for: InputPause.mapMove)
            guard !Task.isCancelled else { return }
            do {
                var answer = (box: asked, codes: try await fetchCodes(asked))
                if answer.codes.count > 1, asked != view {
                    guard !Task.isCancelled else { return }
                    let wanted = self?.wantedView ?? view
                    self?.cache.remember(answer.codes, for: asked)
                    self?.pendingBox = wanted
                    answer = (wanted, try await fetchCodes(wanted))
                }
                guard !Task.isCancelled else { return }
                self?.didAnswer(answer.codes, for: answer.box)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, let self else { return }
                pendingBox = nil
                self.error = error
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        pendingBox = nil
    }

    private func didAnswer(_ codes: Set<String>, for box: BBox) {
        pendingBox = nil
        error = nil
        answered = (box, codes)
        cache.remember(codes, for: box)
        onAnswer?()
    }

    // The wider box can include a neighbour, so only a single-country answer is reused
    private func knownAnswer(box: BBox, view: BBox) -> (box: BBox, codes: Set<String>)? {
        if let tight = cache.value(for: view) { return (view, tight) }
        if let widened = cache.value(for: box) { return widened.count <= 1 ? (box, widened) : nil }
        return cache.newest(where: { $0.contains(view) && $1.count <= 1 }).map { (box, $0) }
    }

    private var soleCountry: Country? {
        catalog.countries.count == 1 ? catalog.countries.first : nil
    }

    private static func viewBox(_ region: MKCoordinateRegion) -> BBox {
        BBox(region: region).snapped(divisions: viewDivisions)
    }

    private static func lookupBox(_ region: MKCoordinateRegion) -> BBox {
        BBox(region: region).snapped(divisions: lookupDivisions, margin: lookupMargin)
    }

    private static func isClear(_ box: BBox, of country: Country) -> Bool {
        guard let extent = country.defaultView else { return false }
        return !box.intersects(extent.expanded(by: countryMargin))
    }
}
