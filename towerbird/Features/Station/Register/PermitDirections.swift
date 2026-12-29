import SwiftUI

struct PermitDirection: Identifiable {
    struct DirectionBand: Hashable {
        let key: String
        let generation: String?
        let name: String
        var isInService: Bool
    }

    struct Row: Identifiable {
        let height: Double?
        var bands: [DirectionBand]
        var id: String { height.map { String($0) } ?? "none" }
    }

    let azimuth: Azimuth
    var rows: [Row]
    var isIndoor: Bool
    var id: Azimuth { azimuth }

    static func directions(for permits: [Permit]) -> [PermitDirection] {
        var directions: [Azimuth: PermitDirection] = [:]
        for permit in permits {
            let label = permit.label
            let band = DirectionBand(
                key: "\(label?.rat?.rawValue ?? "-"):\(label?.labelMhz.map(String.init) ?? "-"):\(label?.variant ?? "-")",
                generation: label?.rat?.generation,
                name: label?.displayName ?? .missingValue,
                isInService: permit.isInService
            )
            for sector in permit.sectors ?? [] {
                let azimuth = Azimuth(sector.azimuth)
                var direction = directions[azimuth] ?? PermitDirection(azimuth: azimuth, rows: [], isIndoor: true)
                direction.isIndoor = direction.isIndoor && sector.isIndoor
                let rowIndex: Int
                if let index = direction.rows.firstIndex(where: { $0.height == sector.antennaHeightMeters }) {
                    rowIndex = index
                } else {
                    direction.rows.append(Row(height: sector.antennaHeightMeters, bands: []))
                    rowIndex = direction.rows.count - 1
                }
                if let bandIndex = direction.rows[rowIndex].bands.firstIndex(where: { $0.key == band.key }) {
                    if band.isInService { direction.rows[rowIndex].bands[bandIndex].isInService = true }
                } else {
                    direction.rows[rowIndex].bands.append(band)
                }
                directions[azimuth] = direction
            }
        }
        return directions.values
            .map { direction in
                var sorted = direction
                sorted.rows.sort { ($0.height ?? .infinity) < ($1.height ?? .infinity) }
                return sorted
            }
            .sorted { $0.azimuth < $1.azimuth }
    }
}

enum PermitOrder {
    static func precedes(_ lhs: Permit, _ rhs: Permit) -> Bool {
        let lhsRat = (lhs.label?.rat ?? .other).sortOrder
        let rhsRat = (rhs.label?.rat ?? .other).sortOrder
        if lhsRat != rhsRat { return lhsRat < rhsRat }
        let lhsRailway = lhs.label?.isRailway == true
        let rhsRailway = rhs.label?.isRailway == true
        if lhsRailway != rhsRailway { return !lhsRailway }
        let lhsMhz = lhs.label?.labelMhz ?? .max
        let rhsMhz = rhs.label?.labelMhz ?? .max
        if lhsMhz != rhsMhz { return lhsMhz < rhsMhz }
        let order = (lhs.number ?? "").localizedStandardCompare(rhs.number ?? "")
        if order != .orderedSame { return order == .orderedAscending }
        return lhs.id < rhs.id
    }
}

extension Permit.Label {
    var displayName: String {
        if let name, !name.isEmpty { return name }
        if let rat, rat != .other { return String(localized: "\(rat.name), unknown band", comment: "A technology whose band isn't known, e.g. LTE, unknown band") }
        return .missingValue
    }
}
