import SwiftUI

struct GuestWelcome: View {
    let reason: GuestWelcomeContent.Reason

    var body: some View {
        ScrollView {
            GuestWelcomeContent(reason: reason)
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { GuestSignInBar() }
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

struct GuestWelcomeContent: View {
    enum Reason {
        case invitation
        case required
    }

    let reason: Reason

    @Environment(AppModel.self) private var app

    fileprivate static let readableWidth: CGFloat = 520

    var body: some View {
        VStack(spacing: 32) {
            hero
            benefits
        }
        .frame(maxWidth: Self.readableWidth)
        .frame(maxWidth: .infinity)
    }

    private var hero: some View {
        VStack(spacing: 16) {
            AppMark(size: 80)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Group {
                    switch reason {
                    case .invitation: Text("Do more with an account")
                    case .required: Text("Sign in to continue")
                    }
                }
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)
                Group {
                    switch reason {
                    case .invitation:
                        if app.offers(.submissions) {
                            Text("Sign in to submit and watch stations")
                        } else {
                            Text("Sign in to watch stations")
                        }
                    case .required: Text("This page is only for signed-in users")
                    }
                }
                .font(.body)
                .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        }
    }

    private var benefits: some View {
        VStack(alignment: .leading, spacing: 22) {
            if app.offers(.lists) {
                BenefitRow("Lists", detail: "Group stations and microwave links, share them and watch their changes.", systemImage: "list.star")
            }
            BenefitRow("Watch stations", detail: "Get notified about changes to stations you watch.", systemImage: "bell.badge")
            if app.offers(.submissions) {
                BenefitRow("Suggest changes", detail: "Add stations and fix cells or azimuths. Every change is reviewed.", systemImage: "square.and.pencil")
            }
            if app.offers(.comments) {
                BenefitRow("Comments and photos", detail: "Share what you see on site.", systemImage: "text.bubble")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GuestSignInBar: View {
    @Environment(AppModel.self) private var app
    @Environment(\.isListColumn) private var isListColumn

    var body: some View {
        VStack(spacing: 12) {
            SignInButton {
                HStack(spacing: 8) {
                    if app.auth.isSigningIn {
                        ProgressView()
                            .tint(.white)
                    }
                    Text("Sign In with \(app.server.host)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
            }
            .glassProminentButtonStyle()
            .controlSize(.large)
            Group {
                if app.catalog.settings?.isSignUpApprovalRequired == true {
                    Text("You'll sign in or create an account on \(app.server.host). An administrator approves new accounts first.")
                } else {
                    Text("You'll sign in or create an account on \(app.server.host).")
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: GuestWelcomeContent.readableWidth)
        .padding(.horizontal, 24)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        .background(isListColumn ? Color.clear : Color(uiColor: .systemGroupedBackground))
    }
}

private struct BenefitRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let systemImage: String

    init(_ title: LocalizedStringKey, detail: LocalizedStringKey, systemImage: String) {
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
