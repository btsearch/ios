import PhotosUI
import SwiftUI

struct OpenedCommentPhoto: Equatable {
    let commentID: Comment.ID
    let index: Int
}

struct StationCommentsTab: View {
    let comments: LoadState<[Comment]>?
    let retry: () -> Void
    let post: () async -> Bool
    @Bindable var draft: CommentDraft
    let actions: ContentActions
    let highlighted: Comment.ID?
    @Binding var openedPhoto: OpenedCommentPhoto?

    @Environment(AppModel.self) private var app
    @State private var pickerItems: [PhotosPickerItem] = []
    @FocusState private var isComposing: Bool

    private static let showsRemainingBelow = 100
    private static let photoSize: CGFloat = 68

    var body: some View {
        if app.auth.isSignedIn {
            CardSection {
                composer
            }
        }

        switch shownComments {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: 120)
        case .failed:
            TabPlaceholder(title: "Couldn't Load Comments", systemImage: "exclamationmark.triangle") {
                Button("Try Again", action: retry)
                    .glassButtonStyle()
            }
        case let .loaded(comments) where comments.isEmpty:
            TabPlaceholder(title: "No Comments Yet", systemImage: "bubble.left.and.bubble.right") {
                if !app.auth.isSignedIn { signInButton }
            }
        case let .loaded(comments):
            CardSection {
                ForEach(comments) { comment in
                    CommentRow(comment: comment, actions: actions, isHighlighted: comment.id == highlighted, openedPhoto: openedPhoto(of: comment))
                        .id(comment.id)
                }
            }
            if !app.auth.isSignedIn { signInButton }
        }
    }

    private var shownComments: LoadState<[Comment]> {
        guard case let .loaded(all) = comments else { return comments ?? .loading }
        return .loaded(all.filter { app.moderation.shows($0, by: $0.author) })
    }

    private func openedPhoto(of comment: Comment) -> Binding<Int?> {
        Binding {
            openedPhoto?.commentID == comment.id ? openedPhoto?.index : nil
        } set: { index in
            openedPhoto = index.map { OpenedCommentPhoto(commentID: comment.id, index: $0) }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .bottom, spacing: 8) {
                PhotosPicker(selection: $pickerItems, maxSelectionCount: max(1, draft.freeSlots), matching: .images, preferredItemEncoding: .compatible) {
                    Image(systemName: "photo.badge.plus")
                        .font(.title3)
                }
                .buttonStyle(.borderless)
                .disabled(draft.freeSlots == 0 || draft.isPosting)
                .accessibilityLabel("Add images")
                TextField("Add a comment", text: $draft.text, axis: .vertical)
                    .lineLimit(1...6)
                    .focused($isComposing)
                    .disabled(draft.isPosting)
                if draft.remaining < Self.showsRemainingBelow {
                    Text(draft.remaining, format: .number)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(draft.remaining < 0 ? Color.red : Color.secondary)
                        .accessibilityLabel(Text("Characters left: \(draft.remaining)"))
                }
                Button {
                    Task {
                        if await post() { isComposing = false }
                    }
                } label: {
                    if draft.isPosting {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                    }
                }
                .buttonStyle(.borderless)
                .disabled(!draft.canPost)
                .accessibilityLabel("Post comment")
            }
            if !draft.photos.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(Array(draft.photos.enumerated()), id: \.element.id) { index, photo in
                            draftPhotoView(photo, number: index + 1)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            if draft.hasUnreadablePhotos {
                Text("Couldn't add some images")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            if !draft.photos.isEmpty && draft.trimmed.isEmpty {
                Text("Write a comment to post these images")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if draft.isAwaitingApproval {
                Text("Comment sent. Others will see it once it's approved.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            pickerItems = []
            Task { await addPhotos(items) }
        }
    }

    private func draftPhotoView(_ photo: CommentDraft.Attachment, number: Int) -> some View {
        ZStack {
            Color(uiColor: .tertiarySystemFill)
            if let preview = photo.encoded?.preview {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
            }
        }
        .frame(width: Self.photoSize, height: Self.photoSize)
        .clipShape(.rect(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Button {
                draft.removePhoto(photo.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Color.white, Color.black.opacity(0.6))
                    .padding(4)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(draft.isPosting)
            .accessibilityLabel(Text("Remove image \(number)"))
        }
    }

    private var signInButton: some View {
        SignInButton("Sign In to Comment")
            .glassButtonStyle()
    }

    private func addPhotos(_ items: [PhotosPickerItem]) async {
        let ids = draft.reserveSlots(items.count)
        for (item, id) in zip(items, ids) {
            draft.complete(id, with: await Self.encode(item))
        }
    }

    private static func encode(_ item: PhotosPickerItem) async -> CommentPhotoEncoder.Encoded? {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return await CommentPhotoEncoder.encode(data)
    }
}

private struct CommentRow: View {
    let comment: Comment
    let actions: ContentActions
    let isHighlighted: Bool
    @Binding var openedPhoto: Int?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            profileLink {
                AvatarView(url: comment.author?.avatarURL, name: comment.author?.displayName ?? "?", size: 32)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    profileLink {
                        Text(comment.author?.displayName ?? UserRef.deletedAccountName)
                            .font(.subheadline.weight(.semibold))
                    }
                    Text(Formatting.relative(comment.createdAt))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    CommentMenu(comment: comment, author: comment.author, actions: actions)
                }
                Text(comment.linkedContent)
                    .textSelection(.enabled)
                    .opensMentions()
                if comment.isPending {
                    Text("Waiting for approval")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
                if !photos.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                                Button { openedPhoto = index } label: {
                                    RemoteImage(url: photo.url, pointSize: 72)
                                        .frame(width: 72, height: 72)
                                        .clipShape(.rect(cornerRadius: 8, style: .continuous))
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(String(localized: "Photo \(index + 1)"))
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.accentColor.opacity(isHighlighted ? 0.14 : 0))
                .padding(.horizontal, -8)
        }
        .animation(.easeInOut, value: isHighlighted)
        .photoViewer(index: $openedPhoto) { photos }
    }

    private var photos: [PhotoViewer.Item] {
        (comment.attachments ?? []).map { PhotoViewer.Item(id: $0.id, url: $0.url.url, author: comment.author, uploadedAt: comment.createdAt) }
    }

    @ViewBuilder
    private func profileLink<Label: View>(@ViewBuilder _ label: () -> Label) -> some View {
        if let username = comment.author?.username {
            NavigationLink(route: .user(username: username)) { label() }
                .buttonStyle(.plain)
        } else {
            label()
        }
    }
}
