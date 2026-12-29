import AuthenticationServices
import SwiftUI

struct SignInGate<Label: View>: View {
    let reason: LocalizedStringKey
    let action: () -> Void
    let label: Label

    @Environment(AppModel.self) private var app
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @State private var isAsking = false
    @State private var failure: String?

    init(reason: LocalizedStringKey, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.reason = reason
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button {
            if app.auth.isSignedIn {
                action()
            } else {
                isAsking = true
            }
        } label: {
            label
        }
        .alert("Sign In with \(app.server.host)", isPresented: $isAsking) {
            Button("Sign In") {
                Task {
                    failure = await app.signIn(using: webAuthenticationSession)
                    if failure == nil, app.auth.isSignedIn { action() }
                }
            }
            Button("Not Now", role: .cancel) {}
        } message: {
            Text(reason)
        }
        .errorAlert($failure, title: "Couldn't Sign In")
    }
}
