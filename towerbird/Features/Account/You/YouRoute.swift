import SwiftUI

enum YouRoute: Hashable {
    case notifications, submissions, account, blockedUsers, hiddenContent
    case submission(id: String)
}

struct YouPage: View {
    let route: YouRoute

    var body: some View {
        switch route {
        case .notifications: NotificationsView()
        case .submissions: MySubmissionsView()
        case .account:
            AccountSettingsView()
                .readableFormWidth()
        case .blockedUsers:
            BlockedUsersView()
                .readableFormWidth()
        case .hiddenContent:
            HiddenContentView()
                .readableFormWidth()
        case let .submission(id): SubmissionScreen(id: id)
        }
    }
}
