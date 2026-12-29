import Foundation

struct ProposedSector: Identifiable, Sendable {
    enum Kind: Sendable {
        case added, changed, removed, listed
    }

    let id: String
    let kind: Kind
    let sectorID: Int?
    let key: String?
    let live: Sector?
    let azimuth: Int?

    var ref: SectorRef {
        if kind != .added, let sectorID { return .existing(id: sectorID) }
        return .new(key: key ?? "")
    }
}

struct SectorPlan: Sendable {
    enum CellTarget {
        case cleared
        case proposed(ProposedSector)
        case station(sectorID: Int)
    }

    let sectors: [ProposedSector]

    func target(of cell: Submission.CellEntry) -> CellTarget? {
        if cell.isSectorCleared { return .cleared }
        if let key = cell.sectorKey, let sector = sectors.first(where: { $0.kind != .removed && $0.key == key }) {
            return .proposed(sector)
        }
        guard let id = cell.sectorId else { return nil }
        if let sector = sectors.first(where: { $0.kind != .removed && $0.sectorID == id }) { return .proposed(sector) }
        return .station(sectorID: id)
    }
}

extension Submission.Changes {
    func sectorPlan(live: [Sector]?) -> SectorPlan {
        SectorPlan(sectors: isCompleteSectorList ? completeListPlan(live: live) : actionPlan(live: live ?? []))
    }

    private func completeListPlan(live: [Sector]?) -> [ProposedSector] {
        guard let live else {
            return sectors.enumerated().map { index, entry in
                ProposedSector(id: Self.entryID(index), kind: .listed, sectorID: entry.id, key: entry.key, live: nil, azimuth: entry.azimuth)
            }
        }
        let liveByID = Self.indexed(live)
        let entries = sectors.enumerated().map { index, entry in
            let sector = entry.id.flatMap { liveByID[$0] }
            return ProposedSector(id: Self.entryID(index), kind: sector == nil ? .added : .changed, sectorID: entry.id, key: entry.key, live: sector, azimuth: entry.azimuth)
        }
        let listed = Set(sectors.compactMap(\.id))
        let removed = live.filter { !listed.contains($0.id) }.map { sector in
            ProposedSector(id: "live-\(sector.id)", kind: .removed, sectorID: sector.id, key: nil, live: sector, azimuth: sector.azimuth)
        }
        return entries + removed
    }

    private func actionPlan(live: [Sector]) -> [ProposedSector] {
        let liveByID = Self.indexed(live)
        return sectors.enumerated().compactMap { index, entry -> ProposedSector? in
            let id = Self.entryID(index)
            let sector = entry.id.flatMap { liveByID[$0] }
            switch entry.action {
            case .create?:
                return ProposedSector(id: id, kind: .added, sectorID: nil, key: entry.key, live: nil, azimuth: entry.azimuth)
            case .update?:
                return ProposedSector(id: id, kind: .changed, sectorID: entry.id, key: entry.key, live: sector, azimuth: entry.azimuth)
            case .delete?:
                return ProposedSector(id: id, kind: .removed, sectorID: entry.id, key: entry.key, live: sector, azimuth: sector.map(\.azimuth) ?? entry.azimuth)
            case .other?, nil:
                return nil
            }
        }
    }

    private static func entryID(_ index: Int) -> String { "entry-\(index)" }

    private static func indexed(_ live: [Sector]) -> [Int: Sector] {
        Dictionary(live.map { ($0.id, $0) }) { first, _ in first }
    }
}
