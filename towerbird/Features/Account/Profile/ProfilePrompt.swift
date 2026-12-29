import SwiftUI

struct ProfilePrompt: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let action: LocalizedStringKey
    let destination: URL

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Link(destination: destination) {
                Label(action, systemImage: "pencil")
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            RoundedRectangle.card
                .strokeBorder(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .padding(.horizontal, 16)
    }
}
