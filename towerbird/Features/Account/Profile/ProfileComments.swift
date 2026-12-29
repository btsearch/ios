import SwiftUI

struct ProfileComments: View {
    let summary: UserProfile.CommentSummary
    let author: UserRef
    let isOwner: Bool
    let comments: CursorPager<Comment>
    let actions: ContentActions
    @Binding var operatorFilter: Int?
    let reload: () -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        CardSection("Comments") {
            if shownComments.isEmpty, comments.cursor == nil {
                switch comments.state {
                case .loaded:
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No comments")
                        Group {
                            if isOwner {
                                Text("Your comments will appear here.")
                            } else {
                                Text("This user's comments will appear here.")
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    }
                case .failed:
                    HStack(spacing: 12) {
                        Text("Couldn't load comments")
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button("Try Again", action: reload)
                            .buttonStyle(.bordered)
                    }
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(shownComments) { comment in
                ProfileCommentRow(comment: comment, author: author, actions: actions)
            }
            if comments.cursor != nil {
                moreComments
            }
        } accessory: {
            operatorMenu
        }
    }

    private var shownComments: [Comment] {
        (comments.items ?? []).filter { app.moderation.shows($0, by: author) }
    }

    private var commentTotal: Int? {
        comments.total ?? (operatorFilter == nil ? summary.total : nil)
    }

    private var moreComments: some View {
        VStack(spacing: 8) {
            if let commentTotal {
                Text("Showing \(shownComments.count) of \(commentTotal)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if comments.loadMoreFailed {
                Text("Couldn't load comments")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Button {
                Task { await comments.loadMore() }
            } label: {
                if comments.isLoadingMore {
                    ProgressView()
                } else if comments.loadMoreFailed {
                    Text("Try Again")
                } else {
                    Text("Show More Comments")
                }
            }
            .buttonStyle(.bordered)
            .disabled(comments.isLoadingMore)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var operatorMenu: some View {
        let counts = (summary.operatorCounts ?? []).filter { $0.operatorId != nil }
        if counts.count > 1 {
            Menu {
                Picker("Operator", selection: Binding(
                    get: { operatorFilter },
                    set: { value in
                        operatorFilter = value
                        reload()
                    }
                )) {
                    Text("All \(summary.total)").tag(Int?.none)
                    ForEach(counts, id: \.operatorId) { entry in
                        Text(verbatim: "\(app.catalog.operatorName(entry.operatorId)) \(entry.count)").tag(entry.operatorId)
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    Text(operatorFilter.map { app.catalog.operatorName($0) } ?? String(localized: "All \(summary.total)"))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
            }
        } else {
            Text(summary.total, format: .number)
                .monospacedDigit()
        }
    }
}
