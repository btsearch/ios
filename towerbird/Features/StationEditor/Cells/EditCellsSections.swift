import SwiftUI

struct EditCellsSections: View {
    let draft: StationDraft
    @Binding var editingCell: CellDraft?

    @Environment(AppModel.self) private var app

    var body: some View {
        let removed = Dictionary(grouping: draft.removedCells, by: \.rat)
        let groups = Dictionary(grouping: draft.cells, by: \.rat)
            .merging(removed.mapValues { _ in [] }) { live, _ in live }
            .sorted { $0.key.sortOrder < $1.key.sortOrder }
        ForEach(groups, id: \.key) { rat, cells in
            let cellTools = draft.cellTools(for: rat) { app.catalog.band($0)?.code }
            Section {
                areaCodeRow(rat)
                ForEach(cells) { cell in
                    cellRow(cell)
                }
                ForEach(removed[rat] ?? []) { cell in
                    removedRow(cell)
                }
                toolsRow(cellTools)
            } header: {
                header(for: rat, count: cells.count, isFirst: rat == groups.first?.key)
            }
        }
        addTechnologySection(missing: Rat.known.filter { rat in !groups.contains { $0.key == rat } }, isFirst: groups.isEmpty)
    }

    private func header(for rat: Rat, count: Int, isFirst: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if isFirst {
                cellsHeading
            }
            HStack(spacing: 8) {
                Text(verbatim: rat.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                Text("\(count) cells")
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                Spacer(minLength: 8)
                if Rat.known.contains(rat) {
                    Button {
                        editingCell = draft.newCell(rat: rat)
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("Add \(rat.name) cell"))
                }
            }
        }
        .textCase(nil)
    }

    private var cellsHeading: some View {
        Text("Cells")
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.primary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func areaCodeRow(_ rat: Rat) -> some View {
        if let field = rat.areaField, draft.conventions.sharesAreaCode(rat), !draft.form.carriers(of: rat).isEmpty {
            if let value = draft.form.sharedAreaValue(for: rat) {
                LabeledContent {
                    CellNumberField(
                        isRequired: CellSchema.standalone(rat).requiredFields.contains(field),
                        text: Binding(get: { value }, set: { draft.setSharedAreaCode($0, for: rat) })
                    )
                } label: {
                    SharedAreaCodeLabel(field: field, rat: rat)
                }
            } else {
                HStack(spacing: 8) {
                    Label {
                        Text("\(SharedAreaCodeLabel.title(field: field, rat: rat)): \(draft.form.distinctAreaCodeCount(of: rat)) different values")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    Spacer(minLength: 8)
                    Button("Unify") { draft.unifyAreaCode(rat) }
                        .buttonStyle(.borderless)
                }
            }
        }
    }

    private func cellRow(_ cell: CellDraft) -> some View {
        Button { editingCell = cell } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title(for: cell))
                    let summary = draft.summary(of: cell)
                    GapText(summary.isEmpty ? String(localized: "No identifiers") : summary)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.secondary)
                }
                Spacer(minLength: 8)
                if let status = status(of: cell) {
                    Text(status)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(uiColor: .tertiaryLabel))
            }
            // `.primary` in a list button resolves to the tint
            .foregroundStyle(Color.primary)
        }
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) { draft.removeCell(cell) }
        }
        .swipeActions(edge: .leading) {
            Button("Duplicate", systemImage: "plus.square.on.square") { editingCell = draft.duplicateCell(cell) }
                .tint(.accentColor)
        }
        .contextMenu {
            Button("Duplicate", systemImage: "plus.square.on.square") { editingCell = draft.duplicateCell(cell) }
            Button("Delete", systemImage: "trash", role: .destructive) { withAnimation { draft.removeCell(cell) } }
        }
    }

    private func removedRow(_ cell: CellDraft) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title(for: cell))
                    .strikethrough()
                let summary = draft.summary(of: cell)
                if !summary.isEmpty {
                    GapText(summary)
                        .font(.subheadline)
                        .monospacedDigit()
                        .strikethrough()
                }
            }
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text("Removed"))
            Spacer(minLength: 8)
            Button("Restore", systemImage: "arrow.uturn.backward") {
                withAnimation { draft.restoreCell(cell) }
            }
            .labelStyle(.titleOnly)
            .buttonStyle(.borderless)
        }
    }

    private func title(for cell: CellDraft) -> String {
        var band = app.catalog.band(cell.bandID)?.fullLabel ?? String(localized: "No band")
        if cell.rat == .nr, let mode = cell.mode { band += " \(mode.title)" }
        return .commaJoined(band, draft.sectorName(ref: cell.sectorRef))
    }

    private func status(of cell: CellDraft) -> String? {
        if cell.cellID == nil { return String(localized: "cell-status-new", defaultValue: "New", comment: "A cell added in this edit") }
        return draft.isEdited(cell) ? String(localized: "Edited", comment: "A cell changed in this edit") : nil
    }

    @ViewBuilder
    private func toolsRow(_ tools: [CellToolOffer]) -> some View {
        if !tools.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(tools) { offer in
                        Button(Self.title(of: offer.tool), systemImage: Self.systemImage(of: offer.tool)) { withAnimation { offer.apply() } }
                            .disabled(!offer.isAvailable)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.small)
            .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 10, trailing: 0))
        }
    }

    private static func title(of tool: CellTool) -> String {
        switch tool {
        case .fillEarfcn: String(localized: "Fill In EARFCN")
        case .addRemainingCells: String(localized: "Add Missing Cells")
        case .syncAzimuthsByPci: String(localized: "Set Azimuths by PCI")
        }
    }

    private static func systemImage(of tool: CellTool) -> String {
        switch tool {
        case .fillEarfcn: "antenna.radiowaves.left.and.right"
        case .addRemainingCells: "plus.circle"
        case .syncAzimuthsByPci: "safari"
        }
    }

    private func addTechnologySection(missing: [Rat], isFirst: Bool) -> some View {
        Section {
            if missing.count == 1, let rat = missing.first {
                Button("Add \(rat.title)", systemImage: "plus") { editingCell = draft.newCell(rat: rat) }
            } else if !missing.isEmpty {
                let title: LocalizedStringKey = isFirst ? "Add Cells" : "Add Technology"
                Menu {
                    ForEach(missing, id: \.self) { rat in
                        Button(rat.title) { editingCell = draft.newCell(rat: rat) }
                    }
                } label: {
                    Label(title, systemImage: "plus")
                }
            }
        } header: {
            if isFirst { cellsHeading }
        } footer: {
            if let message = draft.cellMessage(rules: app.catalog.cellRules(for: draft)) {
                Text(message).foregroundStyle(.red)
            }
        }
    }
}
