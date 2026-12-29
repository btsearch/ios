import Foundation

struct AzimuthPreviewLine: Identifiable {
    enum Kind {
        case changed, unchanged, added
    }

    let id: String
    let kind: Kind
    let rowID: String?
    let current: Int?
    let next: Int
    let cellCount: Int
}

struct AzimuthPreview: Identifiable {
    let id = UUID()
    let title: String
    var subtitle: String?
    let lines: [AzimuthPreviewLine]
}

extension StationDraft {
    private static let farthestPairedTurn = 60

    func azimuthPreviewLines(for fetched: [Int]) -> [AzimuthPreviewLine] {
        let sectors = form.sectors
        let nextByRow = Self.pairRows(sectors, fetched)
        let pairedValues = Set(nextByRow.values)
        let emptyRows = sectors.filter { $0.degrees == nil }
        let appendable = max(0, Self.maxSectors - sectors.count)
        let newValues = fetched.filter { !pairedValues.contains($0) }.prefix(emptyRows.count + appendable)

        let paired = sectors.compactMap { sector -> AzimuthPreviewLine? in
            guard let next = nextByRow[sector.id] else { return nil }
            return AzimuthPreviewLine(
                id: "row:\(sector.id)",
                kind: next == sector.degrees ? .unchanged : .changed,
                rowID: sector.id,
                current: sector.degrees,
                next: next,
                cellCount: cellCount(of: sector.ref)
            )
        }
        let added = newValues.enumerated().map { position, next in
            AzimuthPreviewLine(
                id: "new:\(next)",
                kind: .added,
                rowID: position < emptyRows.count ? emptyRows[position].id : nil,
                current: nil,
                next: next,
                cellCount: 0
            )
        }
        return paired + added
    }

    func applyAzimuthPreview(_ lines: [AzimuthPreviewLine], ticked: Set<String>) {
        var blanks = form.sectors.filter { $0.degrees == nil }.map(\.id)
        for line in lines where ticked.contains(line.id) {
            guard line.kind == .added else {
                if let rowID = line.rowID { setAzimuth(String(line.next), forSectorID: rowID) }
                continue
            }
            if let blank = line.rowID.flatMap(blanks.firstIndex(of:)) ?? (blanks.isEmpty ? nil : 0) {
                setAzimuth(String(line.next), forSectorID: blanks.remove(at: blank))
            } else if form.sectors.count < Self.maxSectors {
                addSector(degrees: line.next)
            }
        }
    }

    private static func pairRows(_ rows: [SectorDraft], _ fetched: [Int]) -> [String: Int] {
        var nextByRow: [String: Int] = [:]
        var taken = Set<Int>()
        for value in fetched {
            guard let row = rows.first(where: { $0.degrees == value && nextByRow[$0.id] == nil }) else { continue }
            nextByRow[row.id] = value
            taken.insert(value)
        }

        let freeRows = rows.filter { nextByRow[$0.id] == nil }
        let freeValues = fetched.filter { !taken.contains($0) }
        for pairing in nearPairings(freeRows, freeValues) where nextByRow[pairing.row] == nil && !taken.contains(pairing.next) {
            nextByRow[pairing.row] = pairing.next
            taken.insert(pairing.next)
        }
        return nextByRow
    }

    private static func nearPairings(_ rows: [SectorDraft], _ values: [Int]) -> [(row: String, next: Int)] {
        var pairings: [(row: String, next: Int, distance: Int)] = []
        for row in rows {
            guard let degrees = row.degrees, Azimuth.validDegrees.contains(degrees) else { continue }
            for next in values where Azimuth.validDegrees.contains(next) {
                let distance = Azimuth.turn(from: degrees, to: next)
                if distance <= farthestPairedTurn { pairings.append((row.id, next, distance)) }
            }
        }
        return pairings.enumerated()
            .sorted { ($0.element.distance, $0.offset) < ($1.element.distance, $1.offset) }
            .map { ($0.element.row, $0.element.next) }
    }
}
