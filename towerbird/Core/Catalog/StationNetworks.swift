import Foundation

struct SharedNetwork: Identifiable, Hashable {
    let id: Int?
    let name: String?
    let brand: OperatorBrand

    var displayName: String { name ?? brand.displayName }
}

extension Collection<SharedNetwork> {
    func sortedByBrand() -> [SharedNetwork] {
        sorted { ($0.brand.rank, $0.name ?? "") < ($1.brand.rank, $1.name ?? "") }
    }
}

@MainActor
struct StationNetworks {
    let catalog: Catalog
    let owner: Operator?

    init(catalog: Catalog, station: Station) {
        self.catalog = catalog
        owner = catalog.operatorInfo(for: station)
    }

    private func extraPlmns(of cell: Cell) -> [String] {
        catalog.operators.isEmpty ? [] : cell.extraPlmns(besides: owner?.primaryPlmn)
    }

    func networks(of cell: Cell) -> [SharedNetwork] {
        resolve(extraPlmns(of: cell))
    }

    func sharedByAll(_ cells: [Cell]) -> [SharedNetwork] {
        let codes = cells.map(extraPlmns(of:))
        guard let first = codes.first, codes.allSatisfy({ $0 == first }) else { return [] }
        return resolve(first)
    }

    func networks(of station: Station) -> [SharedNetwork] {
        let guests = (station.guestOperatorIds ?? []).filter { $0 != owner?.id }
        guard !guests.isEmpty else { return resolve((station.cells ?? []).flatMap(extraPlmns(of:))) }
        return ordered(guests.map { network(catalog.operatorInfo($0)) })
    }

    private func resolve(_ plmns: [String]) -> [SharedNetwork] {
        let operators = plmns.map { catalog.operatorInfo(forPlmn: $0) }.filter { $0 == nil || $0?.id != owner?.id }
        return ordered(operators.map { network($0) })
    }

    private func network(_ info: Operator?) -> SharedNetwork {
        guard let info else { return SharedNetwork(id: nil, name: nil, brand: .other) }
        return SharedNetwork(id: info.id, name: info.name, brand: catalog.brand(forOperatorID: info.id))
    }

    private func ordered(_ networks: [SharedNetwork]) -> [SharedNetwork] {
        networks.uniqued(by: \.id).sortedByBrand()
    }
}
