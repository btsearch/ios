import SwiftUI

struct EditStructureSection: View {
    let draft: StationDraft
    let stationsAtLocation: Int

    @Environment(AppModel.self) private var app

    var body: some View {
        Section {
            Picker("Type", selection: Binding(get: { draft.place.structure.type }, set: { draft.setStructureType($0) })) {
                Text("Not set").tag(StructureType?.none)
                ForEach(StructureType.all.keepingCurrent(draft.place.structure.type), id: \.self) { type in
                    Text(type.title).tag(Optional(type))
                }
            }
            .pickerStyle(.menu)
            NavigationLink {
                OwnerPicker(draft: draft, owners: owners, allowsProposals: allowsOwnerProposals)
            } label: {
                LabeledContent("Owner", value: ownerTitle)
            }
            TextField("Structure note", text: Binding(get: { draft.place.structure.note }, set: { draft.setStructureNote($0) }), axis: .vertical)
                .lineLimit(1...4)
        } header: {
            Text("Structure")
        } footer: {
            footer
        }
    }

    @ViewBuilder
    private var footer: some View {
        let sharedBy = draft.staysAtPlace ? stationsAtLocation : 0
        let note = draft.place.structure.note
        let isProposed = draft.place.structure.ownerName != nil
        if sharedBy > 1 || !note.isEmpty || isProposed {
            VStack(alignment: .leading, spacing: 6) {
                if isProposed {
                    Text("This owner isn't on the list yet. An editor will add it when they approve the submission.")
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if sharedBy > 1 {
                        Text("The structure is shared by \(sharedBy) stations at this location.")
                    }
                    Spacer(minLength: 0)
                    if !note.isEmpty {
                        LengthCounter(text: note, limit: StructureDraft.noteMaxLength)
                    }
                }
            }
        }
    }

    private var ownerTitle: String {
        let structure = draft.place.structure
        if let name = structure.ownerName { return StructureOwner.proposedTitle(name) }
        guard let id = structure.ownerID else { return String(localized: "Not set") }
        return owners.first { $0.id == id }?.name ?? "#\(id)"
    }

    private var listedOwners: [StructureOwner]? {
        app.catalog.countryCode(of: draft.subject).flatMap { app.catalog.structureOwners[$0] }
    }

    private var allowsOwnerProposals: Bool {
        draft.conventions.allowsOwnerProposals && listedOwners != nil
    }

    private var owners: [StructureOwner] {
        (listedOwners ?? []).keepingCurrent(draft.station?.location?.structure?.owner, matching: \.id)
    }
}
