import SwiftUI

struct MeasuredCellTable: View {
    let cells: [Cell]
    let columns: [CellColumn]
    let networks: [Int: [SharedNetwork]]
    let hasNotesColumn: Bool
    let open: (Cell) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.cellOnMap) private var cellOnMap

    private enum Style {
        case table, list
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            list
        } else {
            ViewThatFits(in: .horizontal) {
                table
                if hasNotesColumn {
                    ScrollView(.horizontal) {
                        table.fixedSize(horizontal: true, vertical: false)
                    }
                    .scrollIndicators(.hidden)
                } else {
                    list
                }
            }
        }
    }

    private var table: some View {
        let widest = Dictionary(uniqueKeysWithValues: columns.map { ($0.id, widestValues(of: $0)) })
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Self.columnSpacing) {
                ForEach(columns) { column in
                    aligned(Text(verbatim: column.title).cellColumnHeading(), in: column, widest: widest)
                        .tooltip(column.hint)
                }
                if hasNotesColumn {
                    Text(verbatim: FieldText.label(for: "notes"))
                        .cellColumnHeading()
                }
            }
            .padding(.horizontal, Self.inset)
            .padding(.bottom, Self.compactPadding)
            ForEach(cells) { cell in
                row(cell, style: .table) {
                    if !columns.isEmpty {
                        HStack(spacing: Self.columnSpacing) {
                            ForEach(columns) { column in
                                aligned(column.value(cell)?.styled ?? Text(verbatim: ""), in: column, widest: widest)
                            }
                        }
                    }
                }
            }
        }
        .lineLimit(1)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(cells) { cell in
                row(cell, style: .list) {
                    MeasuredCellListRow(cell: cell, columns: columns)
                }
                if cell.id != cells.last?.id {
                    Divider().padding(.leading, Self.inset)
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ cell: Cell, style: Style, @ViewBuilder identifiers: () -> some View) -> some View {
        let day = cell.sightings?.shortLastDay.map { String(localized: "Measured \($0)", comment: "Under a cell of a station's cell table, the last day it was measured") }
        let identifiers = identifiers()
        let hasNotesBeside = style == .table && hasNotesColumn
        let content = VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Self.columnSpacing) {
                if day == nil {
                    identifiers
                        .textSelection(.enabled)
                } else {
                    identifiers
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if hasNotesBeside, cell.hasTableNotes { CellNotes(cell: cell) }
            }
            detailsLine(below: cell, day: day, hasNotesUnder: cell.hasTableNotes && !hasNotesBeside, style: style)
        }
        .padding(.horizontal, Self.inset)
        .padding(.vertical, style == .table ? Self.compactPadding : 8)
        .frame(maxWidth: .infinity, minHeight: day == nil ? nil : 44, alignment: .leading)
        if let day {
            let isOnMap = cell.id == cellOnMap
            content
                .background(isOnMap ? Color.accentColor.opacity(0.14) : .clear)
                .background {
                    Button { open(cell) } label: {
                        Color.clear.contentShape(.rect)
                    }
                    .buttonStyle(.cardRow)
                    .accessibilityLabel(spokenText(cell, day: day))
                    .accessibilityHint("Shows measurements.")
                    .accessibilityAddTraits(isOnMap ? .isSelected : [])
                }
        } else {
            content
        }
    }

    @ViewBuilder
    private func detailsLine(below cell: Cell, day: String?, hasNotesUnder: Bool, style: Style) -> some View {
        let shared = networks[cell.id]
        if day != nil || shared != nil || hasNotesUnder {
            let details = Group {
                if let day {
                    MeasuredDayLabel(text: day)
                        .layoutPriority(1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                if let shared { SharedNetworksButton.cell(shared) }
                if hasNotesUnder {
                    if hasNotesColumn {
                        CellNotes(cell: cell, noteMaxWidth: .infinity)
                    } else {
                        remarks(of: cell)
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                if style == .table {
                    HStack(spacing: 8) { details }
                }
                VStack(alignment: .leading, spacing: 4) { details }
            }
            .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
    }

    private func remarks(of cell: Cell) -> some View {
        Text(verbatim: cell.notes ?? "")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .lineLimit(nil)
            .allowsHitTesting(false)
    }

    // A row that is one button can't be in a Grid, so hidden text sets the widths
    private func aligned(_ text: Text, in column: CellColumn, widest: [String: [CellColumn.Value]]) -> some View {
        ZStack(alignment: .leading) {
            Text(verbatim: column.title)
                .cellColumnHeading()
                .hidden()
            ForEach(widest[column.id] ?? [], id: \.self) { value in
                value.styled
                    .hidden()
            }
            text
        }
        .fixedSize()
    }

    private func widestValues(of column: CellColumn) -> [CellColumn.Value] {
        cells.compactMap(column.value)
            .map(\.hidingDigits)
            .uniqued(by: \.self)
    }

    private func spokenText(_ cell: Cell, day: String) -> String {
        .commaJoined(columns.map { $0.spoken(cell) } + [day])
    }

    private static let inset: CGFloat = 16
    private static let columnSpacing: CGFloat = 16
    private static let compactPadding: CGFloat = 2.5
}

private struct MeasuredCellListRow: View {
    let cell: Cell
    let columns: [CellColumn]

    var body: some View {
        let ownName = columns.first(where: \.namesCell)?.value(cell)?.name
        let identifiers = columns
            .filter { !$0.namesCell }
            .compactMap { $0.labelled(cell) }
        let rest = ownName == nil ? Array(identifiers.dropFirst()) : identifiers
        VStack(alignment: .leading, spacing: 2) {
            if let name = ownName ?? identifiers.first {
                Text(verbatim: name)
                    .fontWeight(.semibold)
            }
            if !rest.isEmpty {
                GapText(String.gapJoined(rest))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .monospacedDigit()
    }
}

private struct MeasuredDayLabel: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Text(verbatim: text)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }
}
