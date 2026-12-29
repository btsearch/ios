import SwiftUI

struct FiltersSheet: View {
    let context: () -> FilterContext
    let close: () -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        let context = context()
        let scoped = context.filters
        let source = context.source

        NavigationStack {
            PanelForm {
                if let register = context.register {
                    Section {
                        Picker("Data source", selection: scoped.source.animation(.snappy(duration: 0.3))) {
                            ForEach(MapFilters.Source.allCases) { option in
                                Text(verbatim: option.title(registerName: register.name)).tag(option)
                            }
                        }
                        .glassSegmentedStyle()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    } header: {
                        Text("Data source")
                    } footer: {
                        if !source.coversEveryCountry, !register.coversEveryCountry {
                            Text("The permit register doesn't cover every country on the map.")
                        }
                    }
                }

                operatorSections(context)

                technologySection(context)

                if source.filtersByStationDetails {
                    Section("Station status") {
                        ForEach(StationStatus.filterable, id: \.self) { status in
                            SelectableRow(isOn: scoped.statuses.contains(status)) {
                                Label {
                                    Text(status.title)
                                } icon: {
                                    Image(systemName: status.symbol)
                                        .foregroundStyle(status.tint)
                                }
                            }
                        }
                    }
                }

                moreSection(context)

                recentSection(context)
            }
            .sidePanelPage()
            .navigationTitle("Filters")
            .modifier(OptionalSubtitle(title: "Filters", text: subtitle(context.summary?())))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") { context.reset() }
                        .disabled(context.activeCount == 0)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark", action: close)
                }
            }
        }
        .task(id: context.licensees?.isOffered == true) {
            if let licensees = context.licensees, licensees.isOffered { licensees.load() }
        }
    }

    private func subtitle(_ summary: MapSummary?) -> String? {
        guard let summary else { return nil }
        guard let total = summary.total else { return summary.isLoading ? String(localized: "Updating map…") : "" }
        if total == 0 { return String(localized: "No locations match") }
        return String(localized: "\(total) locations")
    }

    private func recentSection(_ context: FilterContext) -> some View {
        let scoped = context.filters
        let filters = scoped.wrappedValue

        return Section {
            Toggle("Recently added or updated", isOn: scoped.recentEnabled.animation())
            if filters.recentEnabled {
                ForEach(MapFilters.RecentField.allCases) { field in
                    SelectableRow(isSelected: filters.recentFields.contains(field)) {
                        withAnimation { scoped.wrappedValue.toggleRecentField(field) }
                    } label: {
                        Text(field.title)
                    }
                }
                CommitSlider("Period", value: Binding(
                    get: { Double(scoped.recentDays.wrappedValue) },
                    set: { scoped.recentDays.wrappedValue = Int($0) }
                ), in: Double(MapFilters.recentDaysRange.lowerBound)...Double(MapFilters.recentDaysRange.upperBound), step: 1) {
                    String(localized: "Last \(Int($0)) days")
                }
            }
        } footer: {
            if filters.recentEnabled {
                Text(recentFooter(filters.recentFields))
            }
        }
    }

    private func recentFooter(_ fields: Set<MapFilters.RecentField>) -> LocalizedStringKey {
        if fields.count > 1 { return "Only stations added or updated in this period." }
        return fields.contains(.created) ? "Only stations added in this period." : "Only stations updated in this period."
    }

    private func technologySection(_ context: FilterContext) -> some View {
        let scoped = context.filters
        let filters = scoped.wrappedValue
        let source = context.source

        return Section("Technology") {
            ForEach(Rat.known, id: \.self) { rat in
                SelectableRow(isSelected: filters.rats.contains(rat)) {
                    withAnimation { scoped.rats.contains(rat).wrappedValue.toggle() }
                } label: {
                    TechnologyLabel(generation: rat.generation ?? "", name: rat.name)
                }
                if rat == .nr, source.filtersByStationDetails, filters.rats.contains(.nr) {
                    ForEach(NRMode.filterable, id: \.self) { mode in
                        technologyOption(mode.title, accessibilityLabel: Text("NR mode, \(mode.title)"), isOn: scoped.nrModes.contains(mode))
                    }
                }
            }
            SelectableRow(isSelected: filters.iotOnly) {
                withAnimation { scoped.wrappedValue.iotOnly.toggle() }
            } label: {
                TechnologyLabel(generation: "NB", name: "IoT")
            }
            if source.filtersByStationDetails, filters.iotOnly {
                ForEach(MapFilters.IotType.allCases) { type in
                    technologyOption(type.title, accessibilityLabel: Text("IoT type, \(type.title)"), isOn: scoped.iotTypes.contains(type))
                }
            }
        }
    }

    private func technologyOption(_ title: String, accessibilityLabel: Text, isOn: Binding<Bool>) -> some View {
        SelectableRow(isOn: isOn) {
            Text(verbatim: title)
                .padding(.leading, TechnologyLabel.nameInset)
        }
        .accessibilityLabel(accessibilityLabel)
    }

    @ViewBuilder
    private func operatorSections(_ context: FilterContext) -> some View {
        let scoped = context.filters
        let selected = scoped.wrappedValue.operatorIDs
        let groups = context.options(catalog: app.catalog).operatorGroups

        ForEach(groups, id: \.countryCode) { group in
            Section {
                ForEach(group.inline) { op in
                    SelectableRow(isOn: scoped.operatorIDs.contains(op.id)) {
                        operatorLabel(op)
                    }
                }
                if !group.more.isEmpty {
                    let ticked = group.more.filter { selected.contains($0.id) }
                    NavigationLink {
                        MultiSelectList(
                            "Other Operators",
                            options: group.more.map(\.id),
                            selection: scoped.operatorIDs,
                            name: { app.catalog.operatorInfo($0)?.name ?? "" }
                        ) { id in
                            if let op = app.catalog.operatorInfo(id) { operatorLabel(op) }
                        }
                    } label: {
                        LabeledContent("Other operators", value: SelectionSummary.text(ticked.map(\.name), none: group.more.count.formatted()))
                    }
                }
            } header: {
                if let title = group.title(among: groups.count) {
                    Text(verbatim: title)
                } else {
                    Text("Operators")
                }
            }
        }
    }

    private func operatorLabel(_ op: Operator) -> some View {
        Label {
            Text(op.name)
                .lineLimit(1)
        } icon: {
            OperatorBadge(brand: app.catalog.brand(forOperatorID: op.id), size: 28)
        }
    }

    @ViewBuilder
    private func moreSection(_ context: FilterContext) -> some View {
        let scoped = context.filters
        let filters = scoped.wrappedValue
        let options = context.options(catalog: app.catalog)
        let showsDetails = options.source.filtersByStationDetails
        let bandOptions = options.bandLabels
        let bands = bandOptions + (showsDetails ? [MapFilters.unknownBand] : [])
        let licensees = context.licensees.flatMap { $0.isOffered ? $0 : nil }
        let licenseeOptions = licensees?.all() ?? []

        if showsDetails || !bandOptions.isEmpty || !licenseeOptions.isEmpty {
            Section {
                if showsDetails, options.showsCountryFacet {
                    NavigationLink {
                        MultiSelectList("Countries", options: options.countryFacet, selection: scoped.countryCodes, name: Country.name(for:)) { code in
                            Label {
                                Text(Country.name(for: code))
                            } icon: {
                                Text(Country.flag(for: code))
                            }
                        }
                    } label: {
                        LabeledContent("Countries", value: SelectionSummary.text(filters.countryCodes.sorted().map(Country.name(for:))))
                    }
                }

                if !bandOptions.isEmpty {
                    NavigationLink {
                        MultiSelectList(
                            "Bands",
                            options: bands,
                            selection: scoped.bandLabels,
                            name: FilterOptions.bandTitle,
                            footer: "Bands used by the countries on screen, by downlink frequency in MHz."
                        ) { label in
                            Text(FilterOptions.bandTitle(label))
                                .monospacedDigit()
                        }
                    } label: {
                        LabeledContent("Bands", value: SelectionSummary.text(bands.filter(filters.bandLabels.contains).map(FilterOptions.bandTitle)))
                    }
                }

                if showsDetails {
                    NavigationLink {
                        MultiSelectList("Backhaul", options: BackhaulMedium.allCases, selection: scoped.backhaul, name: \.title) { medium in
                            Label(medium.title, systemImage: medium.systemImage)
                        }
                    } label: {
                        LabeledContent("Backhaul", value: SelectionSummary.text(BackhaulMedium.allCases.filter(filters.backhaul.contains).map(\.title)))
                    }
                }

                if let licensees, !licenseeOptions.isEmpty {
                    let names = Dictionary(licenseeOptions.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
                    NavigationLink {
                        MultiSelectList(
                            "Microwave Link Operators",
                            options: licenseeOptions.map(\.id),
                            selection: licensees.selection,
                            name: { names[$0] ?? "" }
                        ) { id in
                            Text(names[id] ?? "")
                        }
                    } label: {
                        LabeledContent(
                            "Microwave link operators",
                            value: SelectionSummary.text(licensees.selection.wrappedValue.compactMap { names[$0] }.sorted())
                        )
                    }
                }
            }
        }
    }
}

private struct OptionalSubtitle: ViewModifier {
    let title: LocalizedStringKey
    let text: String?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let text {
            if #available(iOS 26, *) {
                content.navigationSubtitle(text)
            } else {
                content.toolbar {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 0) {
                            Text(title)
                                .font(.headline)
                            if !text.isEmpty {
                                Text(verbatim: text)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .lineLimit(1)
                    }
                }
            }
        } else {
            content
        }
    }
}
