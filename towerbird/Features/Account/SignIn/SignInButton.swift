import AuthenticationServices
import SwiftUI

struct SignInButton<Label: View>: View {
    private let label: Label

    @Environment(AppModel.self) private var app
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @State private var failure: String?

    init(@ViewBuilder label: () -> Label) {
        self.label = label()
    }

    var body: some View {
        Button {
            Task { failure = await app.signIn(using: webAuthenticationSession) }
        } label: {
            label
        }
        .disabled(app.auth.isSigningIn)
        .errorAlert($failure, title: "Couldn't Sign In")
    }
}

extension SignInButton where Label == Text {
    init(_ title: LocalizedStringKey = "Sign In") {
        self.init { Text(title) }
    }
}
