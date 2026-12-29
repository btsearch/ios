import SwiftUI

struct EstimatedPlacementLines: View {
    let details: EstimatedSiteDetails

    @Environment(\.unitSystem) private var units

    var body: some View {
        if let line = details.placementLine(units: units) {
            Group {
                Text(verbatim: line.text)
                    .tooltip(line.hint)
                if let detail = line.detail { Text(verbatim: detail) }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
    }
}

struct EstimatedMeasurementNotes: View {
    let details: EstimatedSiteDetails

    var body: some View {
        if details.measuredByText != nil || details.lastSeenText != nil {
            SheetNote {
                SpacedParts {
                    if let measuredBy = details.measuredByText { Text(verbatim: measuredBy) }
                    if let lastSeen = details.lastSeenText { Text(verbatim: lastSeen) }
                }
            }
        }
        if details.isOwnNoteShown {
            SheetNote(systemImage: "eye.slash") {
                Text("Only you can see it until it's confirmed")
            }
        }
    }
}
