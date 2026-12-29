import SwiftUI

struct MultiSelectList<Option: Hashable, Row: View>: View {
    let title: Text
    let options: [Option]
    @Binding var selection: Set<Option>
    let name: (Option) -> String
    let footer: Text?
    let row: (Option) -> Row

    @State private var query = ""

    private static var searchableCount: Int { 10 }

    init(
        _ title: LocalizedStringKey,
        options: [Option],
        selection: Binding<Set<Option>>,
        name: @escaping (Option) -> String,
        footer: LocalizedStringKey? = nil,
        @ViewBuilder row: @escaping (Option) -> Row
    ) {
        self.title = Text(title)
        self.options = options
        _selection = selection
        self.name = name
        self.footer = footer.map { Text($0) }
        self.row = row
    }

    private var isSearchable: Bool { options.count > Self.searchableCount }

    private var shown: [Option] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return options }
        return options.filter { name($0).localizedStandardContains(trimmed) }
    }

    private var offersAll: Bool {
        selection.allSatisfy(options.contains)
    }

    var body: some View {
        let list = List {
            if offersAll, query.isEmpty {
                Section {
                    SelectableRow(isSelected: selection.isEmpty) {
                        selection = []
                    } label: {
                        Text("All")
                    }
                }
                .solidPanelRows()
            }
            Section {
                ForEach(shown, id: \.self) { option in
                    SelectableRow(isSelected: selection.contains(option)) {
                        selection.toggle(option)
                    } label: {
                        row(option)
                    }
                }
            } footer: {
                if let footer, query.isEmpty { footer }
            }
            .solidPanelRows()
        }
        .sidePanelPage()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if shown.isEmpty, !query.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }

        if isSearchable {
            list.searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
        } else {
            list
        }
    }
}
