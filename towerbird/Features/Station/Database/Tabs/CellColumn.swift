import SwiftUI

struct CellColumn: Identifiable {
    struct Value: Hashable {
        var lead: String?
        let text: String
        var spokenName: String?

        var name: String { [lead, text].compactMap { $0 }.joined(separator: " ") }

        var hidingDigits: Value {
            Value(lead: lead.map(Self.masked), text: Self.masked(text))
        }

        var styled: Text {
            let value = Text(verbatim: text)
                .font(.subheadline)
                .monospacedDigit()
            guard let lead else { return value }
            let label = Text(verbatim: lead)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            return Text("\(label) \(value)")
        }

        private static func masked(_ text: String) -> String {
            String(text.map { $0.isNumber ? "0" : $0 })
        }
    }

    let id: String
    let title: String
    var namesCell = false
    var hint: String?
    let value: (Cell) -> Value?

    func labelled(_ cell: Cell) -> String? {
        value(cell).map { "\(title) \($0.name)" }
    }

    func spoken(_ cell: Cell) -> String? {
        value(cell)?.spokenName ?? labelled(cell)
    }

    private static func number(_ field: CellField) -> CellColumn {
        CellColumn(id: field.rawValue, title: field.label) { $0.value(for: field).map { Value(text: String($0)) } }
    }

    private static func number(_ id: String, _ key: KeyPath<Cell, Int?>) -> CellColumn {
        CellColumn(id: id, title: FieldText.label(for: id)) { $0[keyPath: key].map { Value(text: String($0)) } }
    }

    private static func nameColumn(in group: CellGroup) -> CellColumn {
        guard !group.directions.isEmpty else {
            return CellColumn(id: "azimuth", title: String(localized: "Azimuth"), namesCell: true) { group.azimuths[$0.id].map { Value(text: $0) } }
        }
        let hint = String(localized: "The direction in which phones used the cell, not the antenna azimuth")
        return CellColumn(id: "direction", title: String(localized: "Direction"), namesCell: true, hint: hint) { cell in
            group.directions[cell.id].map { direction in
                Value(
                    lead: direction.label,
                    text: "\(direction.degrees)°",
                    spokenName: String.commaJoined(direction.label, String(localized: "\(direction.degrees) degrees"))
                )
            }
        }
    }

    static func columns(for group: CellGroup) -> [CellColumn] {
        let name = nameColumn(in: group)
        let candidates: [CellColumn]
        switch group.rat {
        case .lte:
            candidates = [name, number(.clid), number(.pci), number("eci", \.eci)]
        case .nr where group.schema.isNonStandalone:
            candidates = [name, number(.pci)]
        case .nr:
            candidates = [name, number(.clid), number(.pci), number("nci", \.nci)]
        case .umts:
            candidates = [name, number(.cid), number(.psc)]
        case .gsm:
            candidates = [name, number(.cid), number(.bsic)]
        case .cdma, .iot, .other:
            candidates = []
        }
        return candidates.filter { column in group.cells.contains { column.value($0) != nil } }
    }
}

extension Text {
    func cellColumnHeading() -> Text {
        font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
    }
}
