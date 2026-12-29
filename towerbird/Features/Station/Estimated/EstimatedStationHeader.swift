import SwiftUI

struct EstimatedStationHeader: View {
    let identity: StationIdentity
    var details: EstimatedSiteDetails?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StationIdentityName(identity: identity, wrapsTrailing: true) {
                if let note = identity.note { PlaceTitleNoteText(note: note) }
            }
            if let details {
                VStack(alignment: .leading, spacing: 3) {
                    EstimatedPlacementLines(details: details)
                    EstimatedMeasurementNotes(details: details)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
            }
        }
    }
}
