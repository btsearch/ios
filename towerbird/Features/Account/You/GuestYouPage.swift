import SwiftUI

struct GuestYouPage: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        WordmarkPage(spansWindow: app.window.hasBarsOnTop) {
            Text("Do more with an account")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 18)
            GuestInvitation()
                .opacity(0.84)
                .padding(.top, 2)
        } content: {
            Group {
                // In a wide window the list beside this page shows it
                if app.window.layout == .narrow, let announcement = app.catalog.settings?.announcement {
                    AnnouncementCard(announcement: announcement, server: app.server)
                }
                GuestBenefits()
                    .frame(maxWidth: GuestWelcome.readableWidth)
            }
            .padding(.horizontal, 20)
        }
        .safeAreaInset(edge: .bottom) { GuestSignInBar() }
        .readableFormWidth()
    }
}
