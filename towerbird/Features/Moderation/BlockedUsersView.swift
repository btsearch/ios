import SwiftUI

struct BlockedUsersView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ConcealedList(
            wording: .init(
                title: "Blocked Users",
                systemImage: "hand.raised",
                footer: "You don't see their comments, lists or profiles.",
                failure: "Couldn't Load Blocked Users",
                empty: "You Haven't Blocked Anyone",
                emptyHint: "You can block someone from the menu next to a comment or on a profile.",
                signInHint: "Blocking was added since you last signed in. Sign in again to see who you've blocked.",
                reveal: "Unblock"
            ),
            fetch: { try await app.service.blockedUsers() },
            reveal: { try await app.moderation.setBlocked(false, userID: $0.id) }
        ) { (blocked: BlockedUser) in
            AvatarView(url: blocked.user.avatarURL, name: blocked.user.shownUsername ?? blocked.user.displayName, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: blocked.user.handle)
                Text("Since \(Formatting.shortDate(blocked.blockedAt))", comment: "The day a user was blocked")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
