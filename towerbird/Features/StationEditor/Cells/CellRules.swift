import Foundation

struct NetworkOption: Identifiable, Hashable {
    let code: String
    let name: String
    let operatorID: Int?

    var id: String { code }
}

struct CellRules {
    let planBandIDs: Set<Int>?
    let networks: [NetworkOption]
    let knownNetworkCodes: Set<String>?
    let allowsNetworks: Bool
    let band: @MainActor (Int) -> Band?

    func maxNetworks(_ rat: Rat) -> Int {
        allowsNetworks && !networks.isEmpty ? rat.maxExtraPlmns : 0
    }
}

extension Catalog {
    func cellRules(for draft: StationDraft) -> CellRules {
        let code = countryCode(of: draft.subject)
        let networks = networkOptions(countryCode: code, besides: draft.conventions.primaryPlmn)
        return CellRules(
            planBandIDs: code.flatMap { bandPlans[$0] }.map(Set.init),
            networks: networks,
            knownNetworkCodes: isLoaded && code != nil ? Set(networks.map(\.code)) : nil,
            allowsNetworks: draft.conventions.allowsCellNetworks,
            band: { [weak self] in self?.band($0) }
        )
    }

    func networkOptions(countryCode: String?, besides primary: String?) -> [NetworkOption] {
        guard let countryCode else { return [] }
        let groups = operators(in: countryCode)
        return (groups.main + groups.minor).flatMap { info -> [NetworkOption] in
            let codes = info.allPlmns.sorted()
            return codes.filter { $0 != primary }.map { code in
                NetworkOption(code: code, name: codes.count > 1 ? "\(info.name) \(code)" : info.name, operatorID: info.id)
            }
        }
        .uniqued(by: \.code)
    }
}
