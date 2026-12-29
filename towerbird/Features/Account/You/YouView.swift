import SwiftUI

struct YouView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.isListColumn) private var isListColumn
    @State private var stats: ProfileStats?

    private struct ProfileStats {
        let username: String
        let photos: Int
        let comments: Int
    }

    var body: some View {
        PickList(pages: app.you.pages) {
            if let announcement = app.catalog.settings?.announcement {
                AnnouncementSection(announcement, server: app.server)
            }

            if app.auth.isSignedIn || !isListColumn {
                Section {
                    if app.auth.isSignedIn {
                        PickLink(route: profileRoute, idleBackground: wash) { profileCard }
                            .listRowBackground(wash)
                    } else {
                        GuestWelcomeContent(reason: .invitation)
                            .padding(.vertical, 12)
                            .listRowBackground(Color.clear)
                    }
                }
            }

            if app.auth.isSignedIn {
                Section {
                    PickLink(route: .you(.notifications)) {
                        SettingsLabel("Notifications", systemImage: "bell.badge.fill", color: .red)
                    }
                    .badge(app.notifications.unreadCount)
                    if app.offers(.submissions) {
                        PickLink(route: .you(.submissions)) {
                            SettingsLabel("My Submissions", systemImage: "square.and.pencil", color: .blue)
                        }
                    }
                    PickLink(route: .you(.account)) {
                        SettingsLabel("Account", systemImage: "person.crop.circle.fill", color: .gray)
                    }
                }
            }

            if isListColumn {
                Section("Settings") {
                    Group {
                        PreferenceRows()
                        ServerAndAboutRows()
                    }
                    .solidPanelRows()
                }
            }
        }
        .modifier(YouListStyle(isColumn: isListColumn))
        .safeAreaInset(edge: .bottom) {
            if !app.auth.isSignedIn, !isListColumn || app.you.pages.picked != nil { GuestSignInBar() }
        }
        .navigationTitle("You")
        .navigationBarTitleDisplayMode(app.auth.isSignedIn || isListColumn ? .automatic : .inline)
        .toolbar {
            if !isListColumn {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(route: .settings(.settings)) {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
        }
        .task(id: app.auth.isSignedIn) {
            if app.auth.isSignedIn, app.auth.me == nil, !app.auth.isSigningIn { await app.auth.refreshMe() }
        }
        .task(id: app.auth.me?.username) { await loadStats() }
    }

    private var profileRoute: AppRoute {
        guard let username = app.auth.me?.username else { return .you(.account) }
        return .user(username: username)
    }

    private var wash: RoleWashBackground {
        RoleWashBackground(role: app.auth.me?.role)
    }

    private var profileCard: some View {
        UserIdentityView(UserIdentity(app.auth.me), avatarSize: 64) {
            Group {
                if app.auth.me?.username == nil {
                    Text(verbatim: app.server.host)
                        .lineLimit(1)
                }
                if let line = statsLine {
                    Text(verbatim: line)
                        .lineLimit(1)
                }
            }
            .font(.subheadline)
            .foregroundStyle(Color.secondary)
        }
        .padding(.vertical, 6)
    }

    private var statsLine: String? {
        guard let stats, stats.username == app.auth.me?.username else { return nil }
        let photos = stats.photos > 0 ? String(localized: "\(stats.photos) photos") : nil
        let comments = stats.comments > 0 ? String(localized: "\(stats.comments) comments") : nil
        return String.commaJoined(photos, comments).nonBlankValue
    }

    private func loadStats() async {
        guard let username = app.auth.me?.username,
              let profile = try? await app.service.userProfile(username)
        else { return }
        stats = ProfileStats(username: username, photos: profile.photoCount ?? 0, comments: profile.comments?.total ?? 0)
    }
}

private struct YouListStyle: ViewModifier {
    let isColumn: Bool

    func body(content: Content) -> some View {
        if isColumn {
            content
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .environment(\.hasSolidRows, true)
        } else {
            content
        }
    }
}
