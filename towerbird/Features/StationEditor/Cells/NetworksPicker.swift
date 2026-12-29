import SwiftUI

struct NetworksPicker: View {
    @Binding var selection: [String]
    let options: [NetworkOption]
    let limit: Int

    @Environment(AppModel.self) private var app
    @State private var searchText = ""

    var body: some View {
        let rows = shownRows
        List {
            Section {
                ForEach(rows) { option in
                    row(option, isPicked: selection.contains(option.code))
                }
            } footer: {
                if limit > 0 {
                    Text("At most \(limit) networks besides the owner's.")
                }
            }
        }
        .navigationTitle("Networks")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: Text("Search networks"))
        .overlay {
            if rows.isEmpty, !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
    }

    private func row(_ option: NetworkOption, isPicked: Bool) -> some View {
        SelectableRow(isSelected: isPicked) {
            toggle(option.code)
        } label: {
            HStack(spacing: 12) {
                OperatorBadge(brand: app.catalog.brand(forOperatorID: option.operatorID), size: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: option.name)
                    Text(verbatim: option.code)
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .disabled(!isPicked && selection.count >= limit)
    }

    private var shownRows: [NetworkOption] {
        let stale = selection.filter { code in !options.contains { $0.code == code } }.map { NetworkOption(code: $0, name: $0, operatorID: nil) }
        let all = stale + options
        let query = TextFolding.fold(searchText.trimmingCharacters(in: .whitespaces))
        guard !query.isEmpty else { return all }
        return all.filter { TextFolding.fold($0.name).contains(query) || $0.code.contains(query) }
    }

    private func toggle(_ code: String) {
        if let index = selection.firstIndex(of: code) {
            selection.remove(at: index)
        } else if selection.count < limit {
            selection.append(code)
        }
    }
}
