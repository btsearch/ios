import SwiftUI

struct MeasuredDirectionsTab: View {
    let directions: [MeasuredDirection]
    let brand: OperatorBrand

    @Environment(AppModel.self) private var app

    var body: some View {
        CardSection {
            AzimuthCompass(
                directions: directions.map { AzimuthCompass.Direction(azimuth: Azimuth($0.degrees), spread: $0.wedgeDegrees) },
                color: brand.color,
                title: "Measured directions"
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }

        CardSection("Bands by direction") {
            ForEach(directions) { direction in
                AzimuthBandsRow(name: direction.label, azimuth: Azimuth(direction.degrees), bands: bands(direction), note: note(direction))
            }
        }

        AzimuthsNote(text: "These directions come from measurements. They show where phones used the cells, not where the antennas point.")
    }

    private func bands(_ direction: MeasuredDirection) -> [BandLabel] {
        BandLabel.distinct(in: direction.cells.map { (rat: $0.rat, band: app.catalog.band($0.bandId)) })
    }

    private func note(_ direction: MeasuredDirection) -> String {
        let spread = "\(direction.spreadDegrees)°"
        return .gapJoined(String(localized: "spread \(spread)"), String(localized: "\(direction.people) people"))
    }
}
