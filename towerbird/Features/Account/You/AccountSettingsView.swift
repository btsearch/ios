import SwiftUI

struct AccountSettingsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var signingOut: Server?

    var body: some View {
        let server = app.server

        Form {
            Section {
                UserIdentityView(UserIdentity(app.auth.me), avatarSize: 84, axis: .vertical)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .listRowBackground(Color.clear)
            }

            Section {
                if let username = app.auth.me?.username {
                    NavigationLink(route: .user(username: username)) {
                        Label("View Profile", systemImage: "person.crop.circle")
                    }
                }
                Link(destination: server.accountSettingsPage(.profile)) {
                    ExternalLinkLabel {
                        Label("Edit Profile", systemImage: "person.text.rectangle")
                    }
                }
                Link(destination: server.accountSettingsPage(.security)) {
                    ExternalLinkLabel {
                        Label("Password & Security", systemImage: "lock")
                    }
                }
                Link(destination: server.accountSettingsPage(.account)) {
                    ExternalLinkLabel {
                        Label("Manage Account", systemImage: "person.crop.circle.badge.xmark")
                    }
                }
            } footer: {
                Text("These open \(server.host), where you can also delete your account.")
            }

            if app.auth.offersReporting {
                Section {
                    NavigationLink(route: .you(.blockedUsers)) {
                        Label("Blocked Users", systemImage: "hand.raised")
                    }
                    NavigationLink(route: .you(.hiddenContent)) {
                        Label("Hidden Content", systemImage: "eye.slash")
                    }
                }
            }

            Section {
                Button("Sign Out", role: .destructive) { signingOut = server }
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .pageConfirmation(Text("Sign Out of \(server.host)?"), presenting: $signingOut) { _ in
            Button("Sign Out", role: .destructive) { Task { await app.auth.signOut() } }
        } message: { _ in
            EmptyView()
        }
        .onChange(of: app.auth.isSignedIn) { _, isSignedIn in
            guard !isSignedIn else { return }
            if app.window.layout == .wide {
                app.you.pages.picked = nil
            } else {
                dismiss()
            }
        }
    }
}
