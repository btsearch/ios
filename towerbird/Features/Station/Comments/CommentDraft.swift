import Foundation
import Observation

@MainActor
@Observable
final class CommentDraft {
    struct Attachment: Identifiable {
        let id = UUID()
        var encoded: CommentPhotoEncoder.Encoded?
    }

    var text = "" {
        didSet {
            guard text != oldValue else { return }
            idempotencyKey = nil
            if !text.isEmpty { isAwaitingApproval = false }
        }
    }
    private(set) var photos: [Attachment] = []
    private(set) var hasUnreadablePhotos = false
    private(set) var isAwaitingApproval = false
    private(set) var isPosting = false
    // The server replays an earlier error for the same key, so a changed draft drops it
    @ObservationIgnored private var idempotencyKey: String?

    var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    // The server counts UTF-16 units
    var remaining: Int { Comment.maxLength - trimmed.utf16.count }

    var freeSlots: Int { max(0, Comment.maxAttachments - photos.count) }

    var canPost: Bool {
        !trimmed.isEmpty && remaining >= 0 && !isPosting && !photos.contains { $0.encoded == nil }
    }

    func reserveSlots(_ count: Int) -> [Attachment.ID] {
        let added = (0..<min(count, freeSlots)).map { _ in Attachment() }
        guard !added.isEmpty else { return [] }
        photos += added
        idempotencyKey = nil
        hasUnreadablePhotos = false
        isAwaitingApproval = false
        return added.map(\.id)
    }

    func complete(_ id: Attachment.ID, with encoded: CommentPhotoEncoder.Encoded?) {
        guard let index = photos.firstIndex(where: { $0.id == id }) else { return }
        if let encoded {
            photos[index].encoded = encoded
        } else {
            photos.remove(at: index)
            hasUnreadablePhotos = true
        }
    }

    func removePhoto(_ id: Attachment.ID) {
        photos.removeAll { $0.id == id }
        idempotencyKey = nil
        hasUnreadablePhotos = false
    }

    func post(_ send: (_ text: String, _ jpegPhotos: [Data], _ idempotencyKey: String) async -> Comment?) async -> Bool {
        guard !isPosting else { return false }
        isPosting = true
        defer { isPosting = false }
        let key = idempotencyKey ?? UUID().uuidString
        idempotencyKey = key
        guard let comment = await send(trimmed, photos.compactMap { $0.encoded?.jpeg }, key) else { return false }
        text = ""
        photos = []
        idempotencyKey = nil
        hasUnreadablePhotos = false
        isAwaitingApproval = comment.isPending
        return true
    }
}
