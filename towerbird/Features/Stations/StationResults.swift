import SwiftUI

struct StationResults: View {
    let list: StationsList
    let wanted: StationsQuery?

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units

    var body: some View {
        if !list.stations.isEmpty {
            let freeText = SearchQuery.freeText(in: list.loadedQuery?.filters.searchText ?? "")
            Section {
                ForEach(list.stations) { station in
                    PickLink(route: .station(.database(station.id))) {
                        StationRowLabel(station: station, freeText: freeText, sortValue: sortValue(of: station))
                    }
                }
                PagingFooter(list.pager, failure: "Couldn't load more stations.")
            } header: {
                if let loaded = list.loadedQuery { header(shown: loaded.sort, picked: wanted?.sort ?? loaded.sort) }
            }
        }
    }

    private func sortValue(of station: Station) -> String? {
        switch list.loadedQuery?.sort.field {
        case .updated: return station.updatedAt.map(Formatting.shortRelative)
        case .added: return station.createdAt.map(Formatting.shortRelative)
        case .relevance, .nearest, .siteID, nil: return station.location.flatMap { app.location.distance(to: $0.coordinate) }.map { Formatting.distance($0, units: units) }
        }
    }

    private var nearbyCity: String? {
        guard let city = list.stations.first?.location?.city, !city.isEmpty else { return nil }
        return city
    }

    private var countText: String {
        if let total = list.pager.total { return String(localized: "\(total) stations") }
        if list.pager.cursor != nil { return String(localized: "\(list.stations.count)+ stations") }
        return String(localized: "\(list.stations.count) stations")
    }

    private func header(shown: StationSort, picked: StationSort) -> some View {
        HStack(spacing: 8) {
            Text(shown.listTitle(nearbyCity: nearbyCity))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.accentColor)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Text(countText)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.secondary)
            sortMenu(current: picked)
        }
        .textCase(nil)
    }

    private func sortMenu(current: StationSort) -> some View {
        let model = app.stations
        return Menu {
            ForEach(model.sortFields(for: list)) { field in
                Button {
                    model.pick(field, from: current, in: list)
                } label: {
                    if field == current.field {
                        Label(field.title, systemImage: Self.selectionSymbol(for: current))
                    } else {
                        Text(field.title)
                    }
                }
            }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.subheadline.weight(.semibold))
                .frame(minWidth: 28, minHeight: 28)
                .contentShape(.rect)
        }
        .accessibilityLabel(Text("Sort, \(current.title)"))
        .accessibilityHint("Changes the order of the list.")
    }

    private static func selectionSymbol(for sort: StationSort) -> String {
        guard sort.field.hasDirection else { return "checkmark" }
        return sort.isDescending ? "arrow.down" : "arrow.up"
    }
}
