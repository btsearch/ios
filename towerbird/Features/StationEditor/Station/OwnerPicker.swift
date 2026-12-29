import SwiftUI

struct OwnerPicker: View {
    let draft: StationDraft
    let owners: [StructureOwner]
    let allowsProposals: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    var body: some View {
        let typed = StructureDraft.proposedName(from: searchText)
        let query = TextFolding.fold(typed ?? "")
        let matches = query.isEmpty ? owners : owners.filter { TextFolding.fold($0.name).contains(query) }
        let proposed = draft.place.structure.ownerName
        let foldedProposed = proposed.map(TextFolding.fold)
        let showsProposed = foldedProposed.map { query.isEmpty || $0.contains(query) } ?? false
        let isTaken = foldedProposed == query || owners.contains { TextFolding.fold($0.name) == query }
        let canPropose = allowsProposals && typed != nil && !isTaken
        List {
            if query.isEmpty {
                row(Text("Not set"), isPicked: draft.place.structure.ownerID == nil && proposed == nil) { draft.setOwner(nil) }
            }
            if showsProposed, let proposed {
                row(Text(verbatim: StructureOwner.proposedTitle(proposed)), isPicked: true) {}
            }
            ForEach(matches) { owner in
                row(Text(verbatim: owner.name), isPicked: proposed == nil && draft.place.structure.ownerID == owner.id) { draft.setOwner(owner.id) }
            }
            if canPropose, let typed {
                Button {
                    draft.proposeOwner(typed)
                    dismiss()
                } label: {
                    Label("Propose “\(typed)”", systemImage: "plus")
                }
            }
        }
        .navigationTitle("Owner")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: Text("Search owners"))
        .overlay {
            if let typed, !query.isEmpty, matches.isEmpty, !showsProposed, !canPropose {
                ContentUnavailableView.search(text: typed)
            }
        }
    }

    private func row(_ title: Text, isPicked: Bool, action: @escaping () -> Void) -> some View {
        SelectableRow(isSelected: isPicked) {
            action()
            dismiss()
        } label: {
            title
        }
    }
}
