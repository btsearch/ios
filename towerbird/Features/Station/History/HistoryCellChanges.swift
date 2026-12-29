import SwiftUI

struct HistoryCellEntry {
    let action: HistoryChange.Action
    let cell: HistoryChange.CellChange
}

struct HistoryCellChanges: View {
    let cells: [HistoryCellEntry]

    @Environment(AppModel.self) private var app
    @State private var isExpanded: Bool

    private static let maxCellsOpenByDefault = 4

    init(cells: [HistoryCellEntry]) {
        self.cells = cells
        _isExpanded = State(initialValue: cells.count <= Self.maxCellsOpenByDefault)
    }

    private var isCollapsible: Bool { cells.count > Self.maxCellsOpenByDefault }

    // A `DisclosureGroup` fades its content instead of growing with the card
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, entry in
                    cellView(entry)
                }
            }
            .padding(.bottom, isCollapsible && isExpanded ? 8 : 0)
            .frame(height: isExpanded ? nil : 0, alignment: .top)
            .clipped()
            .opacity(isExpanded ? 1 : 0)
            .accessibilityHidden(!isExpanded)

            if isCollapsible {
                Button {
                    withAnimation(.snappy) { isExpanded.toggle() }
                } label: {
                    Label {
                        isExpanded ? Text("Hide cells") : Text("Show \(cells.count) cells")
                    } icon: {
                        Image(systemName: "chevron.down")
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    .font(.subheadline.weight(.medium))
                }
                .buttonStyle(.borderless)
            }
        }
    }

    private func cellView(_ entry: HistoryCellEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            GapText(title(entry.cell))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color(entry.action))
            if entry.action == .update {
                let fields = (entry.cell.fields ?? []).compactMap { FieldDiff(field: $0, catalog: app.catalog) }
                ForEach(Array(fields.enumerated()), id: \.offset) { _, field in
                    FieldDiffView(diff: field)
                }
            } else if let values = inlineValues(entry) {
                Text(values)
                    .strikethrough(entry.action == .delete)
                    .font(.footnote)
                    .monospacedDigit()
            }
        }
    }

    private func title(_ cell: HistoryChange.CellChange) -> String {
        let technology = [cell.rat?.name, app.catalog.band(cell.bandId)?.fullLabel].compactMap { $0 }.joined(separator: " ")
        let identityField = CellSchema(rat: cell.rat ?? .other, mode: cell.mode).cellIDField
        let identifier = cell.value(for: identityField).map { "\(identityField.label) \($0)" }
        return .gapJoined(technology.isEmpty ? String(localized: "Cell") : technology, identifier)
    }

    private func color(_ action: HistoryChange.Action) -> Color {
        switch action {
        case .create, .delete: action.tint
        case .update, .other: .primary
        }
    }

    private func inlineValues(_ entry: HistoryCellEntry) -> AttributedString? {
        let schema = CellSchema(rat: entry.cell.rat ?? .other, mode: entry.cell.mode)
        let hidden = Set(["rat", "bandId"] + schema.ignoredFields.map(\.rawValue))
        var line = AttributedString()
        for field in entry.cell.fields ?? [] where !hidden.contains(field.field) {
            guard let value = FieldText.value(field.field, field.to ?? field.from, catalog: app.catalog) else { continue }
            if !line.characters.isEmpty { line += AttributedString("  ") }
            var label = AttributedString(FieldText.label(for: field.field) + " ")
            label.foregroundColor = .secondary
            line += label + AttributedString(value)
        }
        return line.characters.isEmpty ? nil : line
    }
}
