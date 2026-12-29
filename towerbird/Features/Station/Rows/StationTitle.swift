import SwiftUI

struct StationTitle: View {
    let operatorName: String
    let siteID: String?
    var marks: [String] = []
    var networks: [SharedNetwork] = []

    var body: some View {
        HStack(spacing: 5) {
            Text(verbatim: operatorName)
                .fontWeight(.semibold)
                .lineLimit(1)
            if !networks.isEmpty {
                SharedNetworksButton.station(networks, showsNames: false)
                    .fixedSize()
            }
            if let siteID {
                Text(SearchHighlight.marked(siteID, firstOf: marks, tint: .accentColor))
                    .lineLimit(1)
                    .layoutPriority(1)
            }
        }
    }
}
