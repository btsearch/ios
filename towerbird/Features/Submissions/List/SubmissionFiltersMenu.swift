import SwiftUI

struct SubmissionFiltersMenu: View {
    @Binding var filter: SubmissionFilter

    @Environment(AppModel.self) private var app

    var body: some View {
        let countries = visibleCountries
        let activeCount = filter.activeCount

        Menu {
            Section {
                Menu {
                    Picker("Status", selection: $filter.status) {
                        Text(SubmissionFilter.title(of: nil)).tag(Submission.Status?.none)
                        ForEach(SubmissionFilter.statuses, id: \.self) { status in
                            Text(SubmissionFilter.title(of: status)).tag(Optional(status))
                        }
                    }
                } label: {
                    Text("Status")
                    Text(SubmissionFilter.title(of: filter.status))
                }
                if countries.count > 1 || !filter.countryCodes.isEmpty {
                    countryMenu(countries)
                }
                operatorMenu(countries)
            }
            if activeCount > 0 {
                ResetFiltersSection { filter = SubmissionFilter() }
            }
        } label: {
            FilterGlyph(activeCount: activeCount)
        }
        .menuActionDismissBehavior(.disabled)
        .accessibilityLabel(LocalizedStringKey.filters(activeCount: activeCount))
    }

    private var visibleCountries: [String] {
        app.catalog.countries
            .filter { $0.isVisible != false }
            .map(\.code)
            .sorted(by: Country.precedes)
    }

    private func countryMenu(_ countries: [String]) -> some View {
        Menu {
            ForEach(countries, id: \.self) { code in
                Toggle(isOn: $filter.countryCodes.contains(code)) {
                    Text(verbatim: Country.flaggedName(for: code))
                }
            }
            if !filter.countryCodes.isEmpty {
                Section {
                    Button("All Countries", systemImage: "xmark") { filter.countryCodes = [] }
                }
            }
        } label: {
            Text("Country")
            Text(countrySummary)
        }
    }

    @ViewBuilder
    private func operatorMenu(_ countries: [String]) -> some View {
        let picked = countries.filter { self.filter.countryCodes.contains($0) }
        let groups = (picked.isEmpty ? countries : picked).compactMap { FilterOptions.operatorGroup(in: $0, catalog: app.catalog) }
        if !groups.isEmpty || !filter.operatorIDs.isEmpty {
            Menu {
                OperatorMenuSections(groups: groups, selection: $filter.operatorIDs)
            } label: {
                Text("Operator")
                Text(SelectionSummary.operators(filter.operatorIDs, catalog: app.catalog))
            }
        }
    }

    private var countrySummary: String {
        SelectionSummary.text(filter.countryCodes.map(Country.name(for:)).sorted())
    }
}
