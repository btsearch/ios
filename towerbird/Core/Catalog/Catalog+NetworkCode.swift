extension Catalog {
    func networkCode(of station: Station) -> String? {
        guard let info = operatorInfo(for: station) else { return nil }
        let own = info.allPlmns
        let broadcast = (station.cells ?? []).flatMap { $0.plmns ?? [] }.filter { own.contains($0) }
        let counts = Dictionary(broadcast.map { ($0, 1) }, uniquingKeysWith: +)
        let highest = counts.values.max()
        let mostUsed = counts.filter { $0.value == highest }.keys
        let main = info.primaryPlmn
        let code = main.flatMap { mostUsed.contains($0) ? $0 : nil } ?? mostUsed.min() ?? main
        return code.map(Self.spacedNetworkCode)
    }

    static func spacedNetworkCode(_ plmn: String) -> String {
        plmn.count > 3 ? "\(plmn.prefix(3)) \(plmn.dropFirst(3))" : plmn
    }
}
