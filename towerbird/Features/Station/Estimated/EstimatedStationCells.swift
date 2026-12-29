import SwiftUI

struct EstimatedStationCells: View {
    let model: EstimatedStationModel
    let station: EstimatedStation
    let sections: [CellSection]
    let isShared: Bool

    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var model = model
        switch model.cells {
        case .loading:
            CellsPlaceholder(station: station)
        case .failed:
            CardSection {
                SheetRetryRow(title: "Couldn't load the measurements") { Task { await model.reloadCells(using: app) } }
            }
        case .loaded where sections.isEmpty:
            CardSection {
                Text(isShared ? "No cells to show yet" : "This country doesn't share measurements publicly")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        case let .loaded(cells):
            StationCellsView(sections: sections, cellOnMap: cellOnMap, collapsedGroups: $model.collapsedGroups) { cell in
                model.openedCell = cells.first { $0.id == cell.id }
            }
        }
    }

    private func cellOnMap(_ coverage: ShownCoverage) -> Int? {
        guard let siteID = coverage.station?.place.siteID, station.siteIDs.contains(siteID) else { return nil }
        return coverage.ready?.cell?.id
    }
}

private struct CellsPlaceholder: View {
    let station: EstimatedStation

    private static let cardHeight: CGFloat = 144

    var body: some View {
        let counts = Dictionary(grouping: station.cells.map(\.rat).filter { $0 != .other }) { $0 }.mapValues(\.count)
        let rats = counts.keys.sorted { $0.sortOrder < $1.sortOrder }
        VStack(spacing: 22) {
            if rats.isEmpty { card }
            ForEach(rats, id: \.self) { rat in
                VStack(spacing: 8) {
                    CellSectionHeader(rat: rat, count: counts[rat] ?? 0, sharedLine: nodeLine(of: rat)) { EmptyView() }
                    card
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading measurements")
    }

    private var card: some View {
        RoundedRectangle.card
            .fill(.quaternary)
            .frame(height: Self.cardHeight)
            .padding(.horizontal, 16)
    }

    private func nodeLine(of rat: Rat) -> String {
        let nodes = station.sites.map(\.node).compactMap { node -> String? in
            switch node {
            case let .enb(id) where rat == .lte: CellField.enbid.labelled(id)
            case let .gnb(id) where rat == .nr: CellField.gnbid.labelled(id)
            default: nil
            }
        }
        return nodes.count == 1 ? nodes[0] : ""
    }
}
