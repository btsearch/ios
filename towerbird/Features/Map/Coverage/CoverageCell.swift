struct CoverageCell: Identifiable, Equatable, Sendable {
    let measured: MeasuredCell
    var azimuth: Azimuth?
    var colorIndex: Int?
    var isMissingFromDatabase = false
    var measuredDirection: CellDirection?

    var id: Int { measured.id }
    var rat: Rat { measured.rat }
    var isDrawable: Bool { measured.geometry != nil }

    var direction: Double? { azimuth?.degrees.map(Double.init) ?? measured.geometry?.bearingDegrees }

    var mapLabel: String { azimuth?.degrees.map { "\($0)°" } ?? measuredDirection?.label ?? number }

    var shortName: String { azimuth?.shortTitle ?? measuredDirection?.label ?? number }

    var name: String { azimuth?.shortTitle ?? measuredDirection?.text ?? measured.number.map(rat.cellIDField.labelled) ?? number }

    var physicalIDText: String? { measured.physicalID.map(rat.physicalIDField.labelled) }

    private var number: String { measured.number.map(String.init) ?? "#\(id)" }
}
