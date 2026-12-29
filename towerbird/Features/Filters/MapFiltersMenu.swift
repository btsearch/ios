import SwiftUI

struct MapFiltersMenu<Label: View>: View {
    let context: () -> FilterContext
    let open: () -> Void
    let label: (Int) -> Label

    @Environment(AppModel.self) private var app

    init(context: @escaping () -> FilterContext, open: @escaping () -> Void, @ViewBuilder label: @escaping (_ activeCount: Int) -> Label) {
        self.context = context
        self.open = open
        self.label = label
    }

    var body: some View {
        let context = context()
        let scoped = context.filters
        let filters = scoped.wrappedValue
        let activeCount = context.activeCount

        Menu {
            Section {
                Button("All Filters", systemImage: "slider.horizontal.3", action: open)
                    .menuActionDismissBehavior(.enabled)
            }

            Section("Technology") {
                ForEach(Rat.known, id: \.self) { rat in
                    Toggle(rat.title, isOn: scoped.rats.contains(rat))
                }
            }

            Section {
                Menu {
                    OperatorMenuSections(groups: context.options(catalog: app.catalog).operatorGroups, selection: scoped.operatorIDs)
                } label: {
                    Text("Operators")
                    Text(SelectionSummary.operators(filters.operatorIDs, catalog: app.catalog))
                }
                if context.source.filtersByStationDetails {
                    Menu {
                        ForEach(StationStatus.filterable, id: \.self) { status in
                            Toggle(status.title, isOn: scoped.statuses.contains(status))
                        }
                    } label: {
                        Text("Station status")
                        Text(SelectionSummary.text(StationStatus.filterable.filter(filters.statuses.contains).map(\.title), of: StationStatus.filterable.count))
                    }
                }
            }

            if activeCount > 0 {
                ResetFiltersSection { context.reset() }
            }
        } label: {
            label(activeCount)
        } primaryAction: {
            open()
        }
        .menuActionDismissBehavior(.disabled)
        .accessibilityLabel(LocalizedStringKey.filters(activeCount: activeCount))
        .accessibilityHint("Opens filters. Double-tap and hold for quick filters.")
    }
}

struct OperatorMenuSections: View {
    let groups: [FilterOptions.OperatorGroup]
    @Binding var selection: Set<Int>

    var body: some View {
        ForEach(groups, id: \.countryCode) { group in
            Section(group.title(among: groups.count) ?? "") {
                ForEach(group.inline) { op in
                    Toggle(op.name, isOn: $selection.contains(op.id))
                }
                if !group.more.isEmpty {
                    Menu("Other Operators") {
                        ForEach(group.more) { op in
                            Toggle(op.name, isOn: $selection.contains(op.id))
                        }
                    }
                }
            }
        }
        if !selection.isEmpty {
            Section {
                Button("All Operators", systemImage: "xmark") { selection = [] }
            }
        }
    }
}
