import SwiftUI

struct EstimatedNeighbourChips: View {
    let stations: [EstimatedStation]
    let currentID: Int
    let show: (Int) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollViewReader { scroll in
            LocationChipsRow {
                ForEach(stations) { station in
                    if station.id == currentID {
                        chip(station, isCurrent: true)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text("\(app.catalog.title(for: station)), this station"))
                    } else {
                        Button { open(station) } label: {
                            chip(station, isCurrent: false)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim: app.catalog.title(for: station)))
                    }
                }
            }
            .onAppear { scroll.scrollTo(currentID) }
        }
    }

    private func chip(_ station: EstimatedStation, isCurrent: Bool) -> some View {
        LocationChip(brand: app.catalog.brand(forOperatorID: station.operatorID), siteID: station.title, isCurrent: isCurrent) { EmptyView() }
    }

    private func open(_ station: EstimatedStation) {
        if case let .estimated(siteID) = station.target {
            show(siteID)
        } else {
            app.push(.station(station.target))
        }
    }
}
