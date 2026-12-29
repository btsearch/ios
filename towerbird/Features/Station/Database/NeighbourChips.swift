import SwiftUI

struct NeighbourChips: View {
    let stations: [Station]
    let currentID: Int

    @Environment(AppModel.self) private var app

    var body: some View {
        LocationChipsRow {
            ForEach(stations) { station in
                if station.id == currentID {
                    chip(station, isCurrent: true)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(spokenLabel(for: station, isCurrent: true))
                        .accessibilityValue(spokenStatus(of: station))
                } else {
                    NavigationLink(route: .station(.database(station.id))) {
                        chip(station, isCurrent: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(spokenLabel(for: station, isCurrent: false))
                    .accessibilityValue(spokenStatus(of: station))
                }
            }
        }
    }

    private func chip(_ station: Station, isCurrent: Bool) -> some View {
        LocationChip(
            brand: app.catalog.brand(forOperatorID: station.operatorId),
            siteID: station.displayID,
            isCurrent: isCurrent,
            isDimmed: station.status != .active
        ) {
            if station.isVirtual {
                Image(systemName: "link")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(VirtualStationBadge.foreground)
            }
            if let status = StatusLabel.flagged(station) {
                StatusTag(label: status)
            }
        }
    }

    private func spokenLabel(for station: Station, isCurrent: Bool) -> Text {
        let title = app.catalog.title(for: station)
        switch (isCurrent, station.isVirtual) {
        case (true, true): return Text("\(title), virtual, this station", comment: "A virtual station, hosted on another station's site, that is the one on screen")
        case (true, false): return Text("\(title), this station")
        case (false, true): return Text("\(title), virtual, hosted on this site")
        case (false, false): return Text(verbatim: title)
        }
    }

    private func spokenStatus(of station: Station) -> String {
        station.status == .active ? "" : station.status.title
    }
}
