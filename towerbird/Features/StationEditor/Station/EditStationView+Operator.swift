import SwiftUI

extension EditStationView {
    var operatorPicker: some View {
        let sections = app.catalog.operatorSections(for: draft.subject)
        return Picker(selection: Binding(get: { draft.operatorID }, set: { id in if let id { selectOperator(id) } })) {
            if draft.operatorID == nil {
                Text("Not set").tag(Int?.none)
            }
            ForEach(sections) { section in
                Section {
                    ForEach(section.operators) { info in
                        Label {
                            Text(verbatim: info.name)
                        } icon: {
                            OperatorBadge(brand: app.catalog.brand(forOperatorID: info.id), size: 24)
                        }
                        .tag(Optional(info.id))
                    }
                } header: {
                    if sections.count > 1 {
                        Text(verbatim: Country.flaggedName(for: section.countryCode))
                    }
                }
            }
        } label: {
            Text("Operator")
        }
        .pickerStyle(.navigationLink)
        .disabled(sections.isEmpty)
    }

    var hostPicker: some View {
        let candidates = draft.hostCandidates
        let current = draft.hostInPlace
        return Picker("Host station", selection: Binding(get: { draft.hostInPlace }, set: { draft.setHostStation($0) })) {
            Text("None").tag(Int?.none)
            if let current, !candidates.contains(where: { $0.id == current }) {
                Text(verbatim: draft.neighbours?.value?.first { $0.id == current }.map { app.catalog.title(for: $0) } ?? "#\(current)")
                    .tag(Optional(current))
            }
            ForEach(candidates) { station in
                Text(verbatim: app.catalog.title(for: station)).tag(Optional(station.id))
            }
        }
        .pickerStyle(.menu)
        .disabled(candidates.isEmpty && current == nil)
    }

    func selectOperator(_ id: Int) {
        let next = draft.subject(withOperator: id)
        let oldCountry = app.catalog.countryCode(of: draft.subject)
        let newCountry = app.catalog.countryCode(of: next)
        let clearsOwner = draft.isNewStation && oldCountry != nil && oldCountry != newCountry && !draft.joinsExistingLocation
        withAnimation { draft.setOperator(id, conventions: app.catalog.editConventions(for: next), clearsOwner: clearsOwner) }
    }
}
