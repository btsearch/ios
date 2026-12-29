import Foundation

enum CoverageDirections {
    private static let azimuthSpread = 20.0

    // Takes every band's cells, or the colors would change with the band
    static func colorIndexes(of cells: [MeasuredCell], station: Station?) -> [Int: Int] {
        let azimuths = (station?.sectors ?? []).compactMap { Azimuth($0.azimuth).degrees }.map(Double.init)
        guard azimuths.isEmpty else {
            return colorIndexes(of: cells, among: azimuths, spread: azimuthSpread) { station?.azimuth(of: $0)?.degrees.map(Double.init) }
        }
        let bearings = cells.compactMap { $0.geometry?.bearingDegrees }
        return colorIndexes(of: cells, among: bearings, spread: MeasuredDirection.maxSpread) { $0.geometry?.bearingDegrees }
    }

    static func directionIndexes(of bearings: [Double]) -> [Int] {
        let groups = Directions.groups(of: bearings, spread: azimuthSpread)
        return bearings.map { bearing in groups.firstIndex { $0.contains(Directions.withinCircle(bearing)) } ?? 0 }
    }

    private static func colorIndexes(of cells: [MeasuredCell], among degrees: [Double], spread: Double, direction: (MeasuredCell) -> Double?) -> [Int: Int] {
        let groups = Directions.groups(of: degrees, spread: spread)
        let colorCount = colorCount(forDirections: groups.count)
        let colors = Dictionary(uniqueKeysWithValues: groups.enumerated().flatMap { index, group in group.map { ($0, index % colorCount) } })
        return cells.reduce(into: [:]) { indexes, cell in
            indexes[cell.id] = direction(cell).flatMap { colors[Directions.withinCircle($0)] }
        }
    }

    // One direction past a full round would sit next to the first one in the same color
    private static func colorCount(forDirections count: Int) -> Int {
        let colors = CoveragePalette.directionCount
        return count > colors && count % colors == 1 ? colors - 1 : colors
    }
}
