import SwiftUI

struct EstimatedSitesOverflowNote: View {
    let overflow: EstimatedSitesOverflow

    var body: some View {
        Text(verbatim: overflow.text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 360, alignment: .leading)
            .glassBackground(in: .rect(cornerRadius: 20))
    }
}
