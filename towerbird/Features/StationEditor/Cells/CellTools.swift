import Foundation

enum CellTool {
    case fillEarfcn, addRemainingCells, syncAzimuthsByPci
}

struct CellToolOffer: Identifiable {
    let tool: CellTool
    let isAvailable: Bool
    let apply: @MainActor () -> Void

    var id: CellTool { tool }
}

private struct LteIdentity {
    let enbid: Int
    let clid: Int

    var eci: Int { CellIdentity.eci(enbid: enbid, clid: clid) }
}

private struct LteSequence: Hashable {
    let enbid: Int
    let startClid: Int
}

extension StationDraft {
    func cellTools(for rat: Rat, bandCode: (Int) -> String?) -> [CellToolOffer] {
        var tools: [CellToolOffer] = []
        if rat == .lte, !conventions.earfcnByBandCode.isEmpty {
            let fills = earfcnFillsByCellID(bandCode: bandCode)
            tools.append(CellToolOffer(tool: .fillEarfcn, isAvailable: !fills.isEmpty) { self.fillChannels(fills) })
        }
        if rat == .lte, let rule = conventions.lteSectorRule {
            let remaining = remainingLteCells(rule: rule)
            tools.append(CellToolOffer(tool: .addRemainingCells, isAvailable: !remaining.isEmpty) { self.addCells(remaining) })
        }
        if rat == .lte || rat == .nr {
            let assignments = sectorAssignmentsByPci(for: rat)
            tools.append(CellToolOffer(tool: .syncAzimuthsByPci, isAvailable: !assignments.isEmpty) { self.assignSectors(assignments) })
        }
        return tools
    }

    private func earfcnFillsByCellID(bandCode: (Int) -> String?) -> [String: Int] {
        var fills: [String: Int] = [:]
        for cell in form.cells where cell.rat == .lte {
            let current = cell.number(.earfcn)
            guard current == nil || current == 0, let bandID = cell.bandID, let code = bandCode(bandID),
                  let earfcn = conventions.earfcnByBandCode[code] else { continue }
            fills[cell.id] = earfcn
        }
        return fills
    }

    private func sectorAssignmentsByPci(for rat: Rat) -> [String: SectorRef] {
        let pciOnBand: (CellDraft) -> String? = { cell in
            guard let band = cell.bandID, let pci = cell.number(.pci) else { return nil }
            return "\(band):\(pci)"
        }
        let pci: (CellDraft) -> String? = { cell in cell.number(.pci).map(String.init) }
        let passes: [(source: Rat, key: (CellDraft) -> String?)] = rat == .nr
            ? [(.nr, pciOnBand), (.nr, pci), (.lte, pci)]
            : [(.lte, pciOnBand), (.lte, pci)]

        let cells = form.cells
        var working = cells
        for pass in passes {
            var sectorByKey: [String: SectorRef] = [:]
            var conflicting = Set<String>()
            for cell in working where cell.rat == pass.source {
                guard let key = pass.key(cell), let sector = cell.sectorRef else { continue }
                if let known = sectorByKey[key], known != sector { conflicting.insert(key) } else { sectorByKey[key] = sector }
            }
            for index in working.indices where working[index].rat == rat && working[index].sectorRef == nil {
                guard let key = pass.key(working[index]), !conflicting.contains(key), let sector = sectorByKey[key] else { continue }
                working[index].sectorRef = sector
            }
        }

        var assignments: [String: SectorRef] = [:]
        for (before, after) in zip(cells, working) where before.sectorRef != after.sectorRef {
            assignments[after.id] = after.sectorRef
        }
        return assignments
    }

    private func remainingLteCells(rule: OperatorConventions.LteSectorRule) -> [CellDraft] {
        guard rule.clidStep > 0, rule.sequenceStart.eciDigitPlace != nil else { return [] }

        var usedEcis = Set<Int>()
        var bandOrder: [Int] = []
        var seedsByBand: [Int: [(cell: CellDraft, identity: LteIdentity)]] = [:]
        for cell in form.cells where cell.rat == .lte {
            guard let clid = cell.number(.clid), (0...CellIdentity.maxLteClid).contains(clid),
                  let enbid = cell.number(.enbid), enbid > 0 else { continue }
            let identity = LteIdentity(enbid: enbid, clid: clid)
            usedEcis.insert(identity.eci)
            guard let bandID = cell.bandID else { continue }
            if seedsByBand[bandID] == nil { bandOrder.append(bandID) }
            seedsByBand[bandID, default: []].append((cell, identity))
        }

        let groups = bandOrder.compactMap { seedsByBand[$0] }
        let sectorCount = rule.targetSectorCount(groups: groups.map { $0.map(\.identity) })
        var additions: [CellDraft] = []
        for seeds in groups {
            let identities = seeds.map(\.identity)
            guard let sequence = rule.resolveSequence(identities, sectorCount: sectorCount)?.sequence else { continue }
            let inSequence = { (identity: LteIdentity) in
                rule.sectorIndex(of: identity, in: sequence, sectorCount: sectorCount) != nil
            }
            let skipsPartialSequence = rule.maxSectors <= OperatorConventions.LteSectorRule.defaultSectorCount && !identities.allSatisfy(inSequence)
            if skipsPartialSequence { continue }
            guard let source = seeds.first(where: { inSequence($0.identity) })?.cell else { continue }
            for sector in 0..<sectorCount {
                let identity = LteIdentity(enbid: sequence.enbid, clid: sequence.startClid + sector * rule.clidStep)
                guard !usedEcis.contains(identity.eci) else { continue }
                additions.append(seriesCell(from: source, clid: identity.clid))
                usedEcis.insert(identity.eci)
            }
        }
        return additions
    }

    private func seriesCell(from source: CellDraft, clid: Int) -> CellDraft {
        var values = source.values
        values[.clid] = String(clid)
        values[.pci] = nil
        if !conventions.sharesAreaCode(.lte) { values[.tac] = nil }
        return CellDraft(rat: .lte, mode: nil, bandID: source.bandID, cellType: source.cellType, values: values, isFlagOn: source.isFlagOn, notes: source.notes, extraPlmns: source.extraPlmns)
    }
}

private extension OperatorConventions.LteSectorRule {
    static let defaultSectorCount = 3

    func startsSequence(_ eci: Int) -> Bool {
        guard let place = sequenceStart.eciDigitPlace else { return false }
        return sequenceStart.values.contains((eci / place) % 10)
    }

    func sectorIndex(of identity: LteIdentity, in sequence: LteSequence, sectorCount: Int) -> Int? {
        guard identity.enbid == sequence.enbid else { return nil }
        let offset = identity.clid - sequence.startClid
        guard offset >= 0, offset % clidStep == 0 else { return nil }
        let index = offset / clidStep
        return index < sectorCount ? index : nil
    }

    func resolveSequence(_ identities: [LteIdentity], sectorCount: Int) -> (sequence: LteSequence, matched: Int)? {
        let candidates = identities.flatMap { identity -> [LteSequence] in
            (0..<sectorCount).compactMap { sector -> LteSequence? in
                let start = identity.clid - sector * clidStep
                let last = start + (sectorCount - 1) * clidStep
                guard start >= 0, last <= CellIdentity.maxLteClid, startsSequence(LteIdentity(enbid: identity.enbid, clid: start).eci) else { return nil }
                return LteSequence(enbid: identity.enbid, startClid: start)
            }
        }
        .uniqued()
        let matches = candidates.map { candidate -> (sequence: LteSequence, matched: Int) in
            let inSequence = identities.filter { sectorIndex(of: $0, in: candidate, sectorCount: sectorCount) != nil }
            return (candidate, Set(inSequence.map(\.clid)).count)
        }
        let most = matches.map { $0.matched }.max()
        let winners = matches.filter { $0.matched == most }
        return winners.count == 1 ? winners[0] : nil
    }

    func targetSectorCount(groups: [[LteIdentity]]) -> Int {
        var count = maxSectors
        while count > Self.defaultSectorCount {
            if groups.contains(where: { resolveSequence($0, sectorCount: count)?.matched == count }) { return count }
            count -= 1
        }
        return Self.defaultSectorCount
    }
}
