import SwiftUI

struct ProfileCommentRow: View {
    let comment: Comment
    let author: UserRef
    let actions: ContentActions

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let station = comment.station {
                    NavigationLink(route: .station(.database(station.id))) {
                        OperatorSiteLabel(operatorID: station.operatorId, siteID: station.displayID)
                            .font(.footnote)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 26)
                            .overlay { Capsule().strokeBorder(Color(uiColor: .separator), lineWidth: 1) }
                    }
                    .buttonStyle(.plain)
                    if let city = station.location?.city {
                        Text(city)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                HStack(spacing: 12) {
                    if let count = comment.attachments?.count, count > 0 {
                        HStack(spacing: 4) {
                            Image(systemName: "photo")
                            Text(count, format: .number)
                        }
                    }
                    Text(Formatting.shortRelative(comment.createdAt))
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize()
                CommentMenu(comment: comment, author: author, actions: actions)
            }
            ExpandableText(Text(comment.linkedContent).font(.subheadline), collapsedLines: 3)
                .textSelection(.enabled)
                .opensMentions()
        }
    }
}
