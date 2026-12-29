import AuthenticationServices
import SwiftUI

extension View {
    func contentActions(_ actions: ContentActions) -> some View {
        modifier(ContentActionsModifier(actions: actions))
    }
}

private struct ContentActionsModifier: ViewModifier {
    @Bindable var actions: ContentActions

    @Environment(AppModel.self) private var app
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession

    private static let undoTime: Duration = .seconds(6)

    func body(content: Content) -> some View {
        let isRenewal = app.auth.isSignedIn
        content
            .overlay(alignment: .bottom) { undoBar }
            .animation(.snappy, value: actions.undoable)
            .sheet(item: $actions.reported, onDismiss: actions.reportDidClose) { subject in
                ReportSheet(subject: subject, onBlock: actions.offerBlock)
            }
            .alert(Text("Block \(actions.blocking?.handle ?? "")?"), isPresented: Binding(isPresent: $actions.blocking), presenting: actions.blocking) { user in
                Button("Block", role: .destructive) { Task { await actions.block(user, in: app.moderation) } }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("You won't see this account's comments, lists or profile. Nobody will be told, and you can unblock the account on the Account page in the You tab.")
            }
            .alert(isRenewal ? Text("Sign In Again") : Text("Sign In with \(app.server.host)"), isPresented: Binding(isPresent: $actions.awaitingSignIn), presenting: actions.awaitingSignIn) { action in
                Button(isRenewal ? "Sign In Again" : "Sign In") { Task { await signIn(then: action) } }
                Button("Not Now", role: .cancel) {}
            } message: { _ in
                if isRenewal {
                    Text("Reporting and blocking were added since you last signed in. Sign in again to use them.")
                } else {
                    Text("Sign in to report content, hide comments and block people.")
                }
            }
            .errorAlert($actions.errorMessage)
    }

    @ViewBuilder
    private var undoBar: some View {
        if let change = actions.undoable {
            NoticeBar(message: change.message, duration: Self.undoTime, onExpire: { actions.undoDidExpire(change) }) {
                Button("Undo") { Task { await actions.undo(change, in: app.moderation) } }
            }
            .padding(.bottom, 12)
            .id(change)
        }
    }

    private func signIn(then action: ContentActions.Action) async {
        if let failure = await app.signIn(using: webAuthenticationSession) {
            actions.errorMessage = failure
        } else if app.auth.holdsReportingScopes {
            await actions.start(action, auth: app.auth, store: app.moderation)
        } else if !app.auth.offersReporting {
            actions.errorMessage = String(localized: "This feature is turned off on \(app.server.host) right now.")
        }
    }
}

private extension ContentActions.Undoable {
    var message: String {
        switch self {
        case .hidden: String(localized: "Comment hidden")
        case let .blocked(user): String(localized: "\(user.handle) is blocked")
        }
    }
}
