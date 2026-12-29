import SwiftUI

struct ProfileContactCard: View {
    let profile: UserProfile
    let isOwner: Bool
    let settingsURL: URL

    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var copiedEmail = false

    var body: some View {
        if profile.hidesContact(signedIn: app.auth.isSignedIn) {
            CardSection("Contact") {
                HStack(spacing: 12) {
                    rowIcon("lock")
                    Text("Sign in to see contact details")
                    Spacer(minLength: 8)
                    SignInButton()
                        .buttonStyle(.bordered)
                }
            }
        } else if let contact = profile.shownContact {
            CardSection("Contact") {
                if let handle = contact.instagram, !handle.isEmpty {
                    contactRow("Instagram", value: "@\(handle)", icon: "camera") {
                        openButton("Open on Instagram", url: URL(string: "https://instagram.com/\(handle)"))
                    }
                }
                if let facebook = contact.facebook, !facebook.isEmpty {
                    let shown = facebook.replacingOccurrences(of: "https://www.", with: "").replacingOccurrences(of: "https://", with: "")
                    contactRow("Facebook", value: shown, icon: "person.2") {
                        openButton("Open on Facebook", url: URL(string: facebook))
                    }
                }
                if let email = contact.email, !email.isEmpty {
                    contactRow("Email", value: email, icon: "envelope") {
                        Button {
                            UIPasteboard.general.string = email
                            copiedEmail = true
                        } label: {
                            Image(systemName: copiedEmail ? "checkmark" : "doc.on.doc")
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(copiedEmail ? "Email address copied" : "Copy email address")
                        .copiedFeedback($copiedEmail)
                        openButton("Send an email", url: URL(string: "mailto:\(email)"))
                    }
                }
            }
        } else if isOwner {
            ProfilePrompt(
                title: "Add contact details",
                detail: "Instagram, Facebook or email, so others can get in touch with you.",
                action: "Add Contact Details",
                destination: settingsURL
            )
        }
    }

    private func contactRow<Actions: View>(_ title: LocalizedStringKey, value: String, icon: String, @ViewBuilder actions: () -> Actions) -> some View {
        HStack(spacing: 12) {
            rowIcon(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(value)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 8)
            HStack(spacing: 14) { actions() }
                .font(.body.weight(.medium))
        }
    }

    private func openButton(_ label: LocalizedStringKey, url: URL?) -> some View {
        Button {
            if let url { openURL(url) }
        } label: {
            Image(systemName: "arrow.up.right")
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    private func rowIcon(_ systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .frame(width: 32, height: 32)
            .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 8, style: .continuous))
            .accessibilityHidden(true)
    }
}
