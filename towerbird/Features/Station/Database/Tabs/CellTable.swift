import SwiftUI

struct CellTable: View {
    let cells: [Cell]
    let columns: [CellColumn]
    let networks: [Int: [SharedNetwork]]
    let showsNotes: Bool

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 5) {
            GridRow {
                if !networks.isEmpty {
                    Text("Networks")
                        .cellColumnHeading()
                }
                ForEach(columns) { column in
                    Text(column.title)
                        .cellColumnHeading()
                }
                if showsNotes {
                    Text(verbatim: FieldText.label(for: "notes"))
                        .cellColumnHeading()
                }
            }
            ForEach(cells) { cell in
                GridRow {
                    if !networks.isEmpty {
                        if let shared = networks[cell.id] {
                            SharedNetworksButton.cell(shared)
                        } else {
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                        }
                    }
                    ForEach(columns) { column in
                        column.value(cell)?.styled ?? Text(verbatim: "")
                    }
                    if showsNotes {
                        CellNotes(cell: cell)
                    }
                }
            }
        }
        .textSelection(.enabled)
        .accessibilityElement(children: .contain)
    }
}
