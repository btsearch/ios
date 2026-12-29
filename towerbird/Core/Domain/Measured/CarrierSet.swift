struct CarrierSet: Decodable, Hashable, Sendable {
    struct Carrier: Decodable, Hashable, Sendable {
        let rat: Rat
        let bandId: Int?
        let earfcn: Int?
        let arfcn: Int?
        let pci: Int?
        let observedSiteId: Int?
    }

    let primaryObservedCellId: Int
    let carriers: [Carrier]
    let sampleCount: Int
}

extension CarrierSet.Carrier {
    var radioChannel: RadioChannel? { RadioChannel(rat: rat, earfcn: earfcn, arfcn: arfcn) }
}
