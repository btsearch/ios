import SwiftUI

struct StationDetailsTab: View {
    let station: Station
    let emfReports: EMFReports
    let subject: StationSubject
    let isWide: Bool
    @Binding var collapsedGroups: Set<CellGroup.Key>
    let openCell: (Cell) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        let sections = CellSection.make(cells: station.cells ?? [], sectors: station.sectors ?? [], catalog: app.catalog)
        StationDetailsColumns(sections: sections, isWide: isWide) {
            overview
        } cells: { sections in
            cells(sections)
        }
    }

    private var sightings: Sightings? {
        station.location == nil ? nil : app.catalog.shownSightings(of: station)
    }

    private func cells(_ sections: [CellSection]) -> some View {
        StationCellsView(
            sections: sections,
            networks: StationNetworks(catalog: app.catalog, station: station),
            cellOnMap: { $0.station?.record?.id == station.id ? $0.ready?.cell?.measured.matchedCellId : nil },
            collapsedGroups: $collapsedGroups,
            openCell: sightings == nil ? nil : openCell
        )
    }

    @ViewBuilder
    private var overview: some View {
        let structure = station.location?.structure

        StationPlaceCard(place: StationPlace(station, catalog: app.catalog), displayID: station.displayID) {
            if let type = structure?.type {
                DetailRow("Structure") {
                    Label(type.title, systemImage: type.systemImage)
                }
            }
            if let owner = structure?.owner {
                DetailRow("Structure owner") {
                    HStack(spacing: 8) {
                        if let brand = app.catalog.ownerBrand(owner) {
                            OperatorBadge(brand: brand, size: 22)
                        }
                        Text(owner.name)
                    }
                }
            }
            if let id = app.catalog.networksIDLabel(for: station) {
                DetailRow(app.catalog.identifierLabel(.networksId, of: station), value: id, monospaced: true)
            }
            if let name = station.identifier(.networksName) {
                DetailRow(app.catalog.identifierLabel(.networksName, of: station), value: name, monospaced: true)
            }
            if let name = station.identifier(.operatorName) {
                DetailRow(app.catalog.identifierLabel(.operatorName, of: station), value: name, monospaced: true)
            }
            if let medium = station.backhaul?.medium {
                DetailRow("Backhaul") {
                    if let symbol = BackhaulMedium(rawValue: medium)?.systemImage {
                        Label(backhaulText(medium), systemImage: symbol)
                    } else {
                        Text(backhaulText(medium))
                    }
                }
            }
        }

        EMFReportsSection(reports: emfReports, subject: subject)

        if let days = sightings?.summary {
            MeasuredCoverageRow(days: days) { app.showOnMap(.coverage(station)) }
        }
    }

    private func backhaulText(_ medium: String) -> String {
        let title = BackhaulMedium.title(for: medium) ?? medium
        guard let speed = station.backhaul?.speedMbps else { return title }
        return "\(title) (\(Formatting.speed(Double(speed), gbpsFractionDigits: 0...1)))"
    }
}
