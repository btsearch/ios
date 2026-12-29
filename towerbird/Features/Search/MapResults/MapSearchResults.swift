import MapKit
import SwiftUI

struct MapSearchResults: View {
    let field: SearchFieldModel
    let results: MapSearchModel
    let onStation: (Station) -> Void
    let onPoint: (CLLocationCoordinate2D) -> Void
    let onPermit: (OfficialSite) -> Void
    let onLink: (MicrowaveLink) -> Void
    let onShowOnMap: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.hasTightRows) private var hasTightRows
    @State private var resolving: String?
    @State private var resolveError: String?

    var body: some View {
        let placement = field.assistPlacement
        let page = placement.covering?.page ?? (field.query.isEmpty ? "recents" : "results")

        VStack(alignment: .leading, spacing: 18) {
            if let problem = placement.problem {
                SearchProblemNote(problem: problem) { field.fixProblem() }
                    .padding(.horizontal, 16)
            }
            VStack(alignment: .leading, spacing: 18) {
                if let covering = placement.covering {
                    SearchAssistView(model: field, assist: covering)
                } else if field.query.isEmpty {
                    SearchRecentsSection(model: field)
                } else {
                    if let keywords = placement.keywords {
                        SearchKeywordsSection(keywords: keywords) { field.choose($0) }
                    }
                    if placement.offersAddFilter {
                        addFilterButton
                    }
                    resultGroups
                }
            }
            .id(page)
            .transition(.blurReplace)
        }
        .animation(.snappy(duration: 0.3), value: page)
        // The rows would otherwise pick up the glass panel's tint
        .buttonStyle(.plain)
        .padding(.vertical, hasTightRows ? 6 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .errorAlert($resolveError)
    }

    private var addFilterButton: some View {
        Button { field.addFilter() } label: {
            actionLabel("Add Filter", systemImage: "plus")
        }
        .padding(.horizontal, 16)
    }

    private func actionLabel(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
            .contentShape(.rect)
    }

    @ViewBuilder
    private var resultGroups: some View {
        if let coordinates = results.coordinates {
            ResultGroup("GPS Coordinates") {
                Button { onPoint(coordinates.coordinate) } label: {
                    ResultRow(
                        icon: ResultIcon(systemImage: "scope", color: .blue),
                        title: Text(verbatim: Formatting.coordinate(coordinates.coordinate)),
                        subtitle: coordinates.placeName.map { Text(verbatim: $0) },
                        monospacedTitle: true
                    )
                }
            }
        }

        if !results.places.isEmpty {
            ResultGroup("Places") {
                ForEach(results.places, id: \.self) { place in
                    Button {
                        Task { await resolve(place) }
                    } label: {
                        ResultRow(
                            icon: ResultIcon(systemImage: "mappin", color: .red),
                            title: Text(verbatim: place.title),
                            subtitle: place.subtitle.isEmpty ? nil : Text(verbatim: place.subtitle),
                            isBusy: resolving == place.title + place.subtitle
                        )
                    }
                }
            }
        }

        if !results.stations.isEmpty {
            ResultGroup("Stations", trailing: results.stationTotal.map { $0.formatted() }, footer: stationsFooter) {
                ForEach(results.stations) { station in
                    Button { onStation(station) } label: {
                        StationRowLabel(station: station, freeText: results.matchedText, badgeSize: 30)
                            .contentShape(.rect)
                    }
                }
                if field.source.takesSearchQuery {
                    Button(action: onShowOnMap) {
                        actionLabel("Show Matches on Map", systemImage: "map")
                    }
                }
            }
        }

        if !results.permits.isEmpty {
            ResultGroup("Stations from the Register") {
                ForEach(results.permits) { site in
                    Button { onPermit(site) } label: {
                        RegisterSiteRowLabel(site: site, freeText: results.matchedText, badgeSize: 30)
                            .contentShape(.rect)
                    }
                }
            }
        }

        if !results.links.isEmpty {
            ResultGroup("Microwave Links") {
                ForEach(results.links) { link in
                    Button { onLink(link) } label: {
                        ResultRow(
                            icon: linkIcon(link),
                            title: Text(link.licensee.displayName),
                            subtitle: Text(linkEnds(link)),
                            detail: link.permit.number.map { Text(highlighted($0)) }
                        )
                    }
                }
            }
        }

        emptyOrErrorState
    }

    @ViewBuilder
    private var emptyOrErrorState: some View {
        if let error = results.errorMessage {
            Text(error)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
        } else if !results.hasResults {
            if results.isSearching {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                ContentUnavailableView {
                    Label("No Results for “\(field.query)”", systemImage: "magnifyingglass")
                } description: {
                    emptyHint
                }
            }
        }
    }

    private var emptyHint: Text {
        if !field.tokens.isEmpty { return Text("Try fewer filters.") }
        if field.source == .register { return Text("Try a station ID, a permit number, or a street name.") }
        return Text("Try a station ID, an eNBID or gNBID, or a street name.")
    }

    private var stationsFooter: Text? {
        guard let total = results.stationTotal, total > results.stations.count else { return nil }
        return Text("Showing \(results.stations.count) of \(total) stations")
    }

    @ViewBuilder
    private func linkIcon(_ link: MicrowaveLink) -> some View {
        if let brand = app.catalog.brand(forLicensee: link.licensee) {
            OperatorBadge(brand: brand, size: 30)
        } else {
            ResultIcon(color: .gray) { LayerSymbolView(symbol: MapSheetLayer.microwaveLinks.symbol, size: 15) }
        }
    }

    private func linkEnds(_ link: MicrowaveLink) -> AttributedString {
        let cities = [link.tx.city, link.rx.city]
            .compactMap { $0?.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !cities.isEmpty else { return AttributedString(localized: "Unknown link ends") }
        var route = AttributedString()
        for city in cities {
            if !route.characters.isEmpty { route += AttributedString(" ↔ ") }
            route += highlighted(city)
        }
        return route
    }

    private func highlighted(_ text: String) -> AttributedString {
        SearchHighlight.marked(text, firstOf: [results.matchedText])
    }

    private func resolve(_ place: MKLocalSearchCompletion) async {
        resolving = place.title + place.subtitle
        defer { resolving = nil }
        do {
            onPoint(try await results.resolve(place))
        } catch is CancellationError {
            return
        } catch {
            resolveError = error.localizedDescription
        }
    }
}

private struct ResultRow<Icon: View>: View {
    let icon: Icon
    let title: Text
    let subtitle: Text?
    var detail: Text? = nil
    var monospacedTitle = false
    var isBusy = false

    @Environment(\.hasTightRows) private var hasTightRows

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    title
                        .font(.body)
                        .monospacedDigit()
                        .monospaced(monospacedTitle)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let detail {
                        detail
                            .font(.footnote)
                            .monospaced()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .layoutPriority(1)
                    }
                }
                if let subtitle {
                    subtitle
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if isBusy { ProgressView() }
        }
        .frame(minHeight: hasTightRows ? 44 : nil)
        .contentShape(.rect)
    }
}
