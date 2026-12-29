import SwiftUI

struct NoticeCard: View {
    let title: Text
    let message: Text
    let systemImage: String
    let tint: Color
    var collapsedLines: Int?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                title
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                if let collapsedLines {
                    ExpandableText(styledMessage, collapsedLines: collapsedLines, buttonFont: .subheadline.weight(.semibold))
                        .tint(tint)
                } else {
                    styledMessage
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(tint.opacity(0.12), in: .card)
        .accessibilityElement(children: collapsedLines == nil ? .combine : .contain)
    }

    private var styledMessage: Text {
        message.font(.subheadline).foregroundStyle(.primary)
    }
}
