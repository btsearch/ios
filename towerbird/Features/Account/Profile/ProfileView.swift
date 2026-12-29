import SwiftUI

struct ProfileView: View {
    let username: String

    @Environment(AppModel.self) private var app
    @State private var phase = Phase.loading
    @State private var photos: LoadState<[Photo]> = .loading
    @State private var viewerIndex: Int?
    @State private var comments = CursorPager<Comment>()
    @State private var operatorFilter: Int?
    @State private var loadedKey: LoadKey?
    @State private var refreshFailure: String?
    @State private var actions = ContentActions()
    @State private var isUnblocking = false

    private enum Phase {
        case loading, notFound
        case loaded(UserProfile)
        case failed(String)
    }

    private struct LoadKey: Hashable {
        let username: String
        // Also changes on signing in, which can reveal contact details
        let moderation: ModerationStore.Revision
    }

    private var loadKey: LoadKey { LoadKey(username: username, moderation: app.moderation.revision) }

    private var profile: UserProfile? {
        guard case let .loaded(profile) = phase else { return nil }
        return profile
    }

    private var settingsURL: URL { app.server.accountSettingsPage(.profile) }

    var body: some View {
        Group {
            switch phase {
            case let .loaded(profile):
                content(profile)
            case .notFound:
                ContentUnavailableView("User Not Found", systemImage: "person.crop.circle.badge.xmark", description: Text("The account doesn't exist or was deleted."))
            case let .failed(message):
                LoadFailureView(title: "Couldn't Load Profile", systemImage: "wifi.exclamationmark", message: message) { Task { await load() } }
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(profile.map { UserIdentity($0).title } ?? String(localized: "Profile"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: app.server.userPage(username)) {
                    Label("Share profile", systemImage: "square.and.arrow.up")
                }
            }
            if let profile, app.offersActions(onContentOf: profile.id) {
                ToolbarItem(placement: .topBarTrailing) {
                    ProfileMenu(profile: profile, actions: actions)
                }
            }
        }
        .photoViewer(index: $viewerIndex) {
            (photos.value ?? []).map { photo in
                PhotoViewer.Item(photo: photo, context: .profile, operatorName: { app.catalog.operatorName($0) })
            }
        }
        .toast($refreshFailure)
        .contentActions(actions)
        .task(id: loadKey) {
            if isUndoOfLoadedComment { loadedKey = loadKey }
            if loadedKey != loadKey {
                await load()
            } else if let profile {
                await loadParts(of: profile, onlyIfMissing: true)
            }
        }
    }

    private var isUndoOfLoadedComment: Bool {
        var previous = app.moderation.revision
        previous.change &-= 1
        guard let shown = app.moderation.lastShownComment, loadedKey == LoadKey(username: username, moderation: previous) else { return false }
        return comments.items?.contains { $0.id == shown } == true
    }

    private var isOwner: Bool { profile.map { $0.id == app.auth.me?.id } ?? false }

    private func content(_ profile: UserProfile) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    ProfileHeader(profile: profile, isOwner: isOwner, settingsURL: settingsURL) {
                        withAnimation { proxy.scrollTo(ScrollTarget.comments, anchor: .top) }
                    } showHunters: {
                        withAnimation { proxy.scrollTo(ScrollTarget.hunters, anchor: .top) }
                    }

                    if app.moderation.hasBlocked(profile) {
                        blockedPanel(profile)
                    } else if profile.isRestricted == true {
                        privatePanel
                    } else if !hasContent(profile), !isOwner {
                        ContentUnavailableView(
                            "Nothing Here Yet",
                            systemImage: "dot.radiowaves.left.and.right",
                            description: Text("This profile has no description, contact details, photos or comments yet.")
                        )
                    } else {
                        about(profile)
                        ProfileContactCard(profile: profile, isOwner: isOwner, settingsURL: settingsURL)
                        hunters(profile).id(ScrollTarget.hunters)
                        photoSection(profile)
                        commentSection(profile).id(ScrollTarget.comments)
                    }
                }
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .refreshable { await load() }
        }
    }

    private enum ScrollTarget: Hashable { case hunters, comments }

    private func hasContent(_ profile: UserProfile) -> Bool {
        bio(of: profile) != nil || profile.hidesContact(signedIn: app.auth.isSignedIn) || profile.shownContact != nil
            || profile.hunterRegionIds != nil || showsPhotos(profile) || (profile.comments?.total ?? 0) > 0
    }

    private func bio(of profile: UserProfile) -> String? {
        guard let bio = profile.bio, !bio.isEmpty else { return nil }
        return bio
    }

    private func showsPhotos(_ profile: UserProfile) -> Bool {
        (profile.photoCount ?? 0) > 0 && photos.value?.isEmpty != true
    }

    private var privatePanel: some View {
        panel("This Profile Is Private", detail: "Only the user can see their full profile.", systemImage: "lock.fill") { EmptyView() }
    }

    private func blockedPanel(_ profile: UserProfile) -> some View {
        panel("You Blocked This Account", detail: "Unblock it to see its comments, lists and profile again.", systemImage: "hand.raised.fill") {
            Button("Unblock") {
                Task {
                    isUnblocking = true
                    defer { isUnblocking = false }
                    await actions.start(.unblock(profile.ref), auth: app.auth, store: app.moderation)
                }
            }
            .glassProminentButtonStyle()
            .controlSize(.large)
            .disabled(isUnblocking)
            .padding(.top, 8)
        }
    }

    private func panel(_ title: LocalizedStringKey, detail: LocalizedStringKey, systemImage: String, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.secondary)
                .frame(width: 52, height: 52)
                .background(Color(uiColor: .tertiarySystemFill), in: .circle)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            action()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 44)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .card)
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func about(_ profile: UserProfile) -> some View {
        if let bio = bio(of: profile) {
            CardSection("About me") {
                Text(bio)
                    .textSelection(.enabled)
            }
        } else if isOwner {
            ProfilePrompt(
                title: "Add a few words about yourself",
                detail: "For example, where you look for stations or what you can help with. Up to 500 characters, no links.",
                action: "Add Description",
                destination: settingsURL
            )
        }
    }

    @ViewBuilder
    private func hunters(_ profile: UserProfile) -> some View {
        if let ids = profile.hunterRegionIds {
            let regions = ids.compactMap { app.catalog.region($0)?.name }
            CardSection("Hunters directory") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 32, height: 32)
                            .background(Color.accentColor.opacity(0.14), in: .rect(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("BTS hunter")
                                .font(.body.weight(.semibold))
                            Text("Helps find and document stations in these regions.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !regions.isEmpty {
                        FlowLayout(spacing: 6, lineSpacing: 6) {
                            ForEach(regions, id: \.self) { name in
                                Text(name)
                                    .font(.footnote.weight(.medium))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color(uiColor: .tertiarySystemFill), in: .capsule)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Regions: \(String.commaJoined(regions))", comment: "The regions of a user in the hunters directory, read by VoiceOver"))
                    }
                }
                Link(destination: app.server.huntersPage) {
                    HStack {
                        Text("Open Hunters Directory")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                    }
                    .font(.subheadline.weight(.medium))
                }
            }
        }
    }

    @ViewBuilder
    private func photoSection(_ profile: UserProfile) -> some View {
        if showsPhotos(profile), let count = profile.photoCount {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text("Photos")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text(count, format: .number)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Color(uiColor: .tertiarySystemFill), in: .capsule)
                }
                .padding(.horizontal, 32)
                switch photos {
                case let .loaded(loaded):
                    PhotoGrid(photos: loaded) { viewerIndex = $0 }
                        .padding(.horizontal, 16)
                case .failed:
                    VStack(spacing: 8) {
                        Text("Couldn't load photos")
                            .foregroundStyle(.secondary)
                        Button("Try Again") { Task { await loadPhotos(profile) } }
                            .buttonStyle(.bordered)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 120)
                }
            }
        }
    }

    @ViewBuilder
    private func commentSection(_ profile: UserProfile) -> some View {
        if let summary = profile.comments {
            ProfileComments(summary: summary, author: profile.ref, isOwner: isOwner, comments: comments, actions: actions, operatorFilter: $operatorFilter, reload: reloadComments)
        }
    }

    private func load() async {
        let key = loadKey
        do {
            let loaded = try await app.service.userProfile(username)
            phase = .loaded(loaded)
            if loadedKey?.moderation.account != key.moderation.account { comments.reset() }
            loadedKey = key
            await loadParts(of: loaded)
        } catch is CancellationError {
            return
        } catch APIError.http(status: 404, code: _, message: _) {
            phase = .notFound
        } catch {
            switch phase {
            case let .loaded(shown) where shown.isBlocked == true && loadedKey != key: phase = .failed(error.localizedDescription)
            case .loaded: refreshFailure = .refreshFailure(error.localizedDescription)
            case .loading, .failed: phase = .failed(error.localizedDescription)
            case .notFound: break
            }
        }
    }

    private func loadParts(of profile: UserProfile, onlyIfMissing: Bool = false) async {
        guard profile.isRestricted != true, profile.isBlocked != true else { return }
        async let commentsLoad: Void = loadComments(onlyIfMissing: onlyIfMissing)
        async let photosLoad: Void = loadPhotos(profile, onlyIfMissing: onlyIfMissing)
        _ = await (commentsLoad, photosLoad)
    }

    private func loadPhotos(_ profile: UserProfile, onlyIfMissing: Bool = false) async {
        if onlyIfMissing, !photos.isLoading { return }
        guard (profile.photoCount ?? 0) > 0 else {
            photos = .loaded([])
            return
        }
        photos = photos.retrying
        guard let result = await LoadState<[Photo]>.result(of: { try await app.service.userPhotos(username) }) else { return }
        photos = photos.settled(by: result)
    }

    private func reloadComments() {
        comments.reset()
        Task { await loadComments() }
    }

    private func loadComments(onlyIfMissing: Bool = false) async {
        if onlyIfMissing, !comments.state.isLoading { return }
        guard profile?.comments != nil else { return }
        let service = app.service
        let username = username
        let filter = operatorFilter
        await comments.load { cursor in
            try await service.userComments(username, operatorID: filter, cursor: cursor)
        }
    }
}
