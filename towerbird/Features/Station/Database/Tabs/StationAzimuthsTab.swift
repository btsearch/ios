import SwiftUI

struct StationAzimuthsTab: View {
    let station: Station
    let brand: OperatorBrand

    @Environment(AppModel.self) private var app

    private var sectors: [Sector] { station.sectors ?? [] }

    var body: some View {
        let sectorIDs = Set(sectors.map(\.id))
        let cells = station.cells ?? []
        let unlinked = cells.count(where: { $0.sectorId.map { !sectorIDs.contains($0) } ?? true })
        let hasLinkedCells = unlinked < cells.count

        CardSection {
            AzimuthCompass(directions: sectors.map { AzimuthCompass.Direction(azimuth: Azimuth($0.azimuth)) }, color: brand.color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        }

        if hasLinkedCells {
            CardSection("Bands by azimuth") {
                ForEach(Array(sectors.enumerated()), id: \.element.id) { index, sector in
                    sectorRow(index: index, sector: sector, cells: cells)
                }
            }
        } else {
            CardSection("Azimuths") {
                ForEach(Array(sectors.enumerated()), id: \.element.id) { index, sector in
                    DetailRow(Sector.name(at: index), value: Azimuth(sector.azimuth).title)
                }
            }
        }

        if unlinked > 0 {
            AzimuthsNote(text: hasLinkedCells
                ? "\(unlinked) cells on this station have no azimuth."
                : "No cell of this station has an azimuth assigned.")
        }
    }

    private func sectorRow(index: Int, sector: Sector, cells: [Cell]) -> some View {
        let bands = BandLabel.distinct(in: cells.filter { $0.sectorId == sector.id }) { app.catalog.band($0) }
        return AzimuthBandsRow(name: Sector.name(at: index), azimuth: Azimuth(sector.azimuth), bands: bands)
    }
}
