import SwiftUI

struct CellEditor: View {
    @State private var cell: CellDraft
    let draft: StationDraft

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    init(cell: CellDraft, draft: StationDraft) {
        _cell = State(initialValue: draft.editingCopy(of: cell))
        self.draft = draft
    }

    var body: some View {
        let position = position
        let rules = rules
        let schema = draft.schema(of: cell)
        NavigationStack {
            Form {
                Section {
                    if cell.mode != nil {
                        Picker("Mode", selection: $cell.mode) {
                            Text(verbatim: "SA").tag(NRMode?.some(.sa))
                            Text(verbatim: "NSA").tag(NRMode?.some(.nsa))
                        }
                        .pickerStyle(.segmented)
                    }
                    Picker("Band", selection: $cell.bandID) {
                        Text("Choose").tag(Int?.none)
                        ForEach(bands) { band in
                            Text(verbatim: band.fullLabel).tag(Optional(band.id))
                        }
                    }
                    .pickerStyle(.menu)
                    Picker("Azimuth", selection: $cell.sectorRef) {
                        Text("None").tag(SectorRef?.none)
                        ForEach(Array(draft.sectors.enumerated()), id: \.element.id) { index, sector in
                            Text(verbatim: "\(Sector.name(at: index)), \(sector.title)").tag(Optional(sector.ref))
                        }
                    }
                    .pickerStyle(.menu)
                    Picker("Type", selection: $cell.cellType) {
                        ForEach(cellTypes, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.menu)
                }

                Section {
                    ForEach(schema.fields, id: \.self) { field in
                        identifierRow(field)
                    }
                    if let identity = draft.derivedIdentity(of: cell) {
                        LabeledContent(identity.label) {
                            Text(verbatim: String(identity.value))
                                .monospacedDigit()
                                .textSelection(.enabled)
                        }
                    }
                } header: {
                    Text("Identifiers")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if let issue = draft.editorIssue(of: cell, rules: rules) {
                            Text(issue)
                                .foregroundStyle(.red)
                        }
                        if schema.isNonStandalone {
                            Text("NSA cells only need the channel and PCI.")
                        }
                    }
                }

                if let flag = schema.toggledFlag {
                    Section {
                        Toggle(isOn: $cell.isFlagOn) {
                            Text(verbatim: flag.label)
                            switch flag {
                            case .supportsIot: Text("NB-IoT or LTE-M")
                            case .supportsRedCap: Text("Reduced Capability NR, SA cells only")
                            }
                        }
                    }
                }

                let maxNetworks = rules.maxNetworks(cell.rat)
                if maxNetworks > 0 || !cell.extraPlmns.isEmpty {
                    Section {
                        NavigationLink {
                            NetworksPicker(selection: $cell.extraPlmns, options: rules.networks, limit: maxNetworks)
                        } label: {
                            LabeledContent("Networks", value: networksSummary)
                        }
                    } footer: {
                        Text("Networks the cell broadcasts besides the station owner's.")
                    }
                }

                Section {
                    TextField("Note", text: $cell.notes, prompt: Text("e.g. building B2"), axis: .vertical)
                        .lineLimit(1...4)
                }

                Section {
                    Button("Duplicate Cell", systemImage: "plus.square.on.square") {
                        draft.saveCell(cell)
                        cell = draft.editingCopy(of: draft.duplicateCell(cell))
                    }
                    .disabled(!draft.canKeep(cell, rules: rules))
                    if position != nil {
                        Button("Delete Cell", systemImage: "trash", role: .destructive) {
                            withAnimation { draft.removeCell(cell) }
                            dismiss()
                        }
                        .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(position.map { String(localized: "\(cell.rat.name) Cell \($0.index) of \($0.count)") } ?? String(localized: "New \(cell.rat.name) Cell"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") {
                        draft.saveCell(cell)
                        dismiss()
                    }
                    .disabled(!draft.canKeep(cell, rules: rules))
                }
            }
        }
    }

    private var networksSummary: String {
        cell.extraPlmns.isEmpty ? String(localized: "None") : cell.extraPlmns.map { app.catalog.plmnName($0) }.joined(separator: ", ")
    }

    private var rules: CellRules { app.catalog.cellRules(for: draft) }

    private var bands: [Band] {
        app.catalog.bands(for: cell.rat, countryCode: app.catalog.countryCode(of: draft.subject))
            .keepingCurrent(app.catalog.band(cell.bandID), matching: \.id)
    }

    private var cellTypes: [CellType] {
        CellType.known.keepingCurrent(cell.cellType)
    }

    private var position: (index: Int, count: Int)? {
        let siblings = draft.cells.filter { $0.rat == cell.rat }
        return siblings.firstIndex { $0.id == cell.id }.map { (index: $0 + 1, count: siblings.count) }
    }

    @ViewBuilder
    private func identifierRow(_ field: CellField) -> some View {
        if field == .gnbidLength {
            Picker(field.label, selection: Binding(
                get: { draft.gnbidLength(of: cell) },
                set: { cell.values[field] = String($0) }
            )) {
                ForEach(CellIdentity.gnbidLengths, id: \.self) { length in
                    Text("\(length) bits").tag(length)
                }
            }
            .pickerStyle(.menu)
        } else {
            let text = Binding(get: { cell.values[field] ?? "" }, set: { cell.values[field] = String($0.digitsOnly.prefix(CellField.maxDigits)) })
            let isRequired = cell.requiredFields.contains(field)
            if field == draft.sharedAreaField(of: cell) {
                LabeledContent {
                    CellNumberField(isRequired: isRequired, text: text)
                } label: {
                    SharedAreaCodeLabel(field: field, rat: cell.rat)
                }
            } else {
                LabeledContent(field.label) {
                    CellNumberField(isRequired: isRequired, text: text)
                }
            }
        }
    }
}
