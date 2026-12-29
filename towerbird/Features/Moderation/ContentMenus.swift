import SwiftUI

struct CommentMenu: View {
    let comment: Comment
    let author: UserRef?
    let actions: ContentActions

    @Environment(AppModel.self) private var app

    var body: some View {
        if app.offersActions(onContentOf: author?.id), !comment.isPending {
            Menu {
                Button("Report Comment", systemImage: "flag") {
                    actions.start(.report(ReportSubject(target: .comment(comment.id), author: author)), in: app)
                }
                Button("Hide Comment", systemImage: "eye.slash") {
                    actions.start(.hide(comment.id, author: author), in: app)
                }
                if let author {
                    Divider()
                    Button("Block User", systemImage: "hand.raised", role: .destructive) { actions.start(.block(author), in: app) }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                    .frame(width: 32, height: 28)
                    .contentShape(.rect)
            }
            .accessibilityLabel("Comment options")
        }
    }
}

struct ProfileMenu: View {
    let profile: UserProfile
    let actions: ContentActions

    @Environment(AppModel.self) private var app

    var body: some View {
        Menu("Profile options", systemImage: "ellipsis") {
            Button("Report Profile", systemImage: "flag") {
                actions.start(.report(ReportSubject(target: .user(profile.id), author: profile.ref)), in: app)
            }
            if !app.moderation.hasBlocked(profile) {
                Divider()
                Button("Block User", systemImage: "hand.raised", role: .destructive) { actions.start(.block(profile.ref), in: app) }
            }
        }
    }
}

struct ReportPhotoButton: View {
    let subject: ReportSubject
    let actions: ContentActions

    @Environment(AppModel.self) private var app

    var body: some View {
        if app.offersActions(onContentOf: subject.author?.id) {
            Button("Report Photo", systemImage: "flag") {
                actions.start(.report(subject), in: app)
            }
        }
    }
}

extension AppModel {
    func offersActions(onContentOf authorID: UserRef.ID?) -> Bool {
        auth.offersReporting && (authorID == nil || authorID != auth.accountID)
    }
}

private extension ContentActions {
    func start(_ action: Action, in app: AppModel) {
        Task { await start(action, auth: app.auth, store: app.moderation) }
    }
}
