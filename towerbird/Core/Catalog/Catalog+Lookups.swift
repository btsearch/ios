extension Catalog {
    func country(_ code: String?) -> Country? {
        guard let code else { return nil }
        return countriesByCode[code]
    }

    func operatorInfo(_ id: Int?) -> Operator? {
        guard let id else { return nil }
        return operatorsByID[id]
    }

    func operatorInfo(forPlmn plmn: String) -> Operator? {
        operatorsByPlmn[plmn]
    }

    func plmnName(_ plmn: String) -> String {
        guard let info = operatorInfo(forPlmn: plmn) else { return plmn }
        return info.allPlmns.count > 1 ? "\(info.name) \(plmn)" : info.name
    }

    func partner(ofOperatorID id: Int?) -> Operator? {
        guard let info = operatorInfo(id) else { return nil }
        let networks = info.sharedNetworkIDs
        guard !networks.isEmpty else { return nil }
        return operators.first { $0.id != info.id && $0.countryCode == info.countryCode && !$0.sharedNetworkIDs.isDisjoint(with: networks) }
    }

    func brand(forOperatorID id: Int?) -> OperatorBrand {
        guard let id, let brand = operatorBrands[id] else { return .other }
        return brand
    }

    func brand(forBrandID id: Int?) -> OperatorBrand? {
        guard let id, let brand = brandsByID[id] else { return nil }
        return OperatorBrand(brand: brand)
    }

    func brand(forLicensee licensee: Licensee?) -> OperatorBrand? {
        guard let licensee else { return nil }
        if let operatorID = licensee.operatorId { return brand(forOperatorID: operatorID) }
        return brand(forBrandID: licensee.brandId)
    }

    func sortedByBrand<Item: Operated>(_ items: [Item]) -> [Item] {
        items.sorted { lhs, rhs in
            (brand(forOperatorID: lhs.operatorId).rank, lhs.id) < (brand(forOperatorID: rhs.operatorId).rank, rhs.id)
        }
    }

    func operatorName(_ id: Int?) -> String {
        operatorInfo(id)?.name ?? OperatorBrand.other.displayName
    }

    func operatorNameOrUnknown(_ id: Int?) -> String {
        operatorInfo(id)?.name ?? .unknownOperator
    }

    func band(_ id: Int?) -> Band? {
        guard let id else { return nil }
        return bandsByID[id]
    }

    func region(_ id: Int?) -> Region? {
        guard let id else { return nil }
        return regionsByID[id]
    }

    func countryCode(forRegionID id: Int?) -> String? {
        region(id)?.countryCode
    }

    func operators(in countryCode: String) -> (main: [Operator], minor: [Operator]) {
        let local = operators.filter { $0.countryCode == countryCode }
        let main = local.filter(\.isMain).sorted { ($0.sortPriority ?? 0, $0.name) < ($1.sortPriority ?? 0, $1.name) }
        let minor = local.filter { !$0.isMain }.sorted { $0.name < $1.name }
        return (main, minor)
    }

    func bandLabels(for codes: [String]) -> [Int] {
        var labels = Set<Int>()
        for code in codes {
            for id in bandPlans[code] ?? [] {
                if let label = bandsByID[id]?.labelMhz, label > 0 { labels.insert(label) }
            }
        }
        return labels.sorted()
    }

    func bands(for rat: Rat, countryCode: String?) -> [Band] {
        let plan = countryCode.flatMap { bandPlans[$0] }.map(Set.init)
        return bands
            .filter { $0.rat == rat && (plan?.contains($0.id) ?? true) && ($0.labelMhz ?? 0) > 0 }
            .sorted { ($0.labelMhz ?? 0, $0.id) < ($1.labelMhz ?? 0, $1.id) }
    }

    func officialSource(in countryCode: String?, key: String? = nil) -> OfficialSource? {
        let sources = (officialSources ?? []).filter { $0.countryCode == countryCode }
        return sources.first { $0.key == key } ?? sources.first(where: \.publishesSites)
    }
}
