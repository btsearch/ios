import SwiftUI

struct LinkedStationRow: View {
    let stationID: Int
    let station: Station?

    var body: some View {
        if let station {
            StationPlaceRow(station: station) {
                if station.isConfirmed {
                    ConfirmedSeal()
                        .font(.subheadline)
                }
            }
        } else {
            pendingRow
        }
    }

    private var pendingRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: PlaceRowLayout.badgeSize, height: PlaceRowLayout.badgeSize)
                .accessibilityHidden(true)
            Text("Station \(String(stationID))")
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
    }
}
