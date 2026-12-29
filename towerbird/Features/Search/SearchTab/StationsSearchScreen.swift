import SwiftUI

struct StationsSearchScreen: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let model = app.stations
        let search = app.search
        let list = model.searching
        let query = model.query(for: list)
        let placement = search.assistPlacement

        List {
            if let problem = placement.problem {
                Section {
                    SearchProblemNote(problem: problem) { search.fixProblem() }
                }
            }

            if let keywords = placement.keywords {
                Section("Filters") {
                    ForEach(keywords) { keyword in
                        Button { search.choose(keyword) } label: {
                            SearchKeywordRow(keyword: keyword)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if placement.offersAddFilter {
                Section {
                    Button("Add Filter", systemImage: "plus") { search.addFilter() }
                }
            }

            StationResults(list: list, wanted: query)
        }
        .accessibilityHidden(placement.covering != nil)
        .listSectionSpacing(.compact)
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if let covering = placement.covering {
                assistPanel(covering)
                    .transition(.opacity)
            } else {
                StationsEmptyState(list: list, wanted: query) { Task { await model.reload(list) } }
            }
        }
        .animation(.snappy(duration: 0.3), value: placement.covering?.page)
        .onAppear {
            model.searchText = search.query
            model.reuseBrowsingResults()
        }
        .onChange(of: search.query) { _, text in model.searchText = text }
        .stationsToolbar(model: model, list: list)
        .loadsStations(into: list)
    }

    private func assistPanel(_ assist: SearchAssist) -> some View {
        ScrollView {
            SearchAssistView(model: app.search, assist: assist)
                .id(assist.page)
                .transition(.blurReplace)
                .padding(.vertical, 16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .card)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .scrollDismissesKeyboard(.interactively)
        .background {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()
        }
    }
}
