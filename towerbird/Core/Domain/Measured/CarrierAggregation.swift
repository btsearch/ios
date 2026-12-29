struct CarrierAggregation: Equatable {
    struct BandUse: Identifiable, Equatable {
        let id: BandKey
        let label: BandLabel
        let physicalIDs: [Int]
        let otherStationIDs: [Int]
    }

    enum BandKey: Hashable {
        case band(Int)
        case unknown(RadioChannel?)

        init(_ bandID: Int?, _ channel: RadioChannel?) {
            self = bandID.map(BandKey.band) ?? .unknown(channel)
        }
    }

    let bandCount: Int
    let bands: [BandUse]
}

extension CarrierAggregation {
    private struct Use {
        let channel: RadioChannel
        let physicalID: Int
        let bandID: Int?
        let siteID: Int?
        let sampleCount: Int

        var key: BandKey { BandKey(bandID, channel) }

        init?(_ carrier: CarrierSet.Carrier, sampleCount: Int) {
            guard let channel = carrier.radioChannel, let pci = carrier.pci else { return nil }
            self.channel = channel
            physicalID = pci
            bandID = carrier.bandId
            siteID = carrier.observedSiteId
            self.sampleCount = sampleCount
        }
    }

    init?(of cell: MeasuredCell, in sets: [CarrierSet], owner: MeasuredCellOwner, band: (Int?) -> Band?) {
        let ownChannel = cell.radioChannel ?? owner.databaseCells.first { $0.id == cell.matchedCellId }?.radioChannel
        let usedSets = sets
            .filter { $0.primaryObservedCellId == cell.id }
            .map { set in
                // The cell's own channel shows up only while a phone switches cells
                set.carriers.compactMap { Use($0, sampleCount: set.sampleCount) }.filter { $0.channel != ownChannel }
            }
            .filter { !$0.isEmpty }
        guard !usedSets.isEmpty else { return nil }

        let ownIDs = Self.ownPhysicalIDs(owner, sets: sets)
        func isElsewhere(_ use: Use) -> Bool {
            if let siteID = use.siteID, !owner.siteIDs.contains(siteID) { return true }
            return ownIDs[use.channel].map { !$0.contains(use.physicalID) } ?? false
        }

        let ownKey = BandKey(cell.bandId, ownChannel)
        bandCount = usedSets.map { Set($0.map(\.key)).union([ownKey]).count }.max() ?? 0
        bands = Dictionary(grouping: usedSets.joined(), by: \.key)
            .map { key, uses in
                let byID = Dictionary(grouping: uses, by: \.physicalID)
                let samples = byID.mapValues { $0.reduce(0) { $0 + $1.sampleCount } }
                let ids = byID.keys.sorted { (-samples[$0, default: 0], $0) < (-samples[$1, default: 0], $1) }
                let elsewhere = Set(uses.filter(isElsewhere).map(\.physicalID))
                return BandUse(
                    id: key,
                    label: BandLabel(rat: uses[0].channel.rat, band: band(uses[0].bandID)),
                    physicalIDs: ids.filter { !elsewhere.contains($0) },
                    otherStationIDs: ids.filter(elsewhere.contains)
                )
            }
            .sorted { $0.order < $1.order }
    }

    // Without a database PCI on a channel, there's no telling whose a measured one is
    private static func ownPhysicalIDs(_ owner: MeasuredCellOwner, sets: [CarrierSet]) -> [RadioChannel: Set<Int>] {
        var ids: [RadioChannel: Set<Int>] = [:]
        for cell in owner.databaseCells {
            if let channel = cell.radioChannel, let pci = cell.physicalID { ids[channel, default: []].insert(pci) }
        }
        for cell in owner.cells {
            if let channel = cell.radioChannel, let pci = cell.physicalID { ids[channel]?.insert(pci) }
        }
        for carrier in sets.lazy.flatMap(\.carriers) {
            if let siteID = carrier.observedSiteId, owner.siteIDs.contains(siteID), let channel = carrier.radioChannel, let pci = carrier.pci {
                ids[channel]?.insert(pci)
            }
        }
        return ids
    }
}

private extension CarrierAggregation.BandUse {
    var order: (Int, Int, Int, Int) {
        let channel = if case let .unknown(channel) = id { channel?.number ?? 0 } else { 0 }
        return (label.rat == .lte ? 0 : 1, label.mhz ?? 0, label.number ?? 0, channel)
    }
}
