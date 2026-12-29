import Foundation

struct CellDirection: Hashable, Sendable {
    let label: String
    let degrees: Int

    var text: String { "\(label) \(degrees)°" }
}

struct MeasuredDirection: Identifiable, Hashable, Sendable {
    static let maxSpread = 30.0

    let label: String
    let degrees: Int
    let spreadDegrees: Int
    let people: Int
    let cells: [MeasuredCell]

    var id: String { label }
    var wedgeDegrees: Double { Double(min(max(spreadDegrees, 1), 359)) }
}

extension Collection<MeasuredCell> {
    // Takes every band's cells, or the labels would change with the band
    func measuredDirections() -> [MeasuredDirection] {
        let measured = filter { $0.geometry != nil }
        let groups = Directions.groups(of: measured.compactMap { $0.geometry?.bearingDegrees }, spread: MeasuredDirection.maxSpread)
        return groups.enumerated().map { index, bearings in
            let cells = measured.filter { cell in
                cell.geometry.map { bearings.contains(Directions.withinCircle($0.bearingDegrees)) } ?? false
            }
            let geometries = cells.compactMap(\.geometry)
            let spread = geometries.reduce(0) { $0 + $1.spreadDegrees } / Double(geometries.count)
            return MeasuredDirection(
                label: "A\(index + 1)",
                degrees: Directions.wholeDegrees(Directions.mean(of: geometries.map(\.bearingDegrees))),
                spreadDegrees: Int(spread.rounded()),
                people: cells.map(\.personCount).max() ?? 0,
                cells: cells
            )
        }
    }
}

extension Collection<MeasuredDirection> {
    func cellDirections() -> [Int: CellDirection] {
        reduce(into: [:]) { directions, direction in
            for cell in direction.cells {
                guard let bearing = cell.geometry?.bearingDegrees else { continue }
                directions[cell.id] = CellDirection(label: direction.label, degrees: Directions.wholeDegrees(bearing))
            }
        }
    }
}
