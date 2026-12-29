import SwiftUI

struct SearchTokenCapsule: View {
    let token: SearchToken

    var body: some View {
        HStack(spacing: 3) {
            Text(verbatim: token.key + ":")
                .monospaced()
                .foregroundStyle(.secondary)
            Text(verbatim: token.values.joined(separator: ", "))
                .fontWeight(.medium)
                .foregroundStyle(.primary)
        }
        .font(.footnote)
        .lineLimit(1)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Color.accentColor.opacity(0.12), in: .rect(cornerRadius: 6, style: .continuous))
    }
}
