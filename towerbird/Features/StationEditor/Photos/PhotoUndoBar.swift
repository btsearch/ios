import SwiftUI

struct PhotoUndoBar: View {
    let photos: PhotoDraft

    private static let undoTime: Duration = .seconds(6)

    var body: some View {
        if let removal = photos.removal {
            NoticeBar(message: String(localized: "Photo removed"), duration: Self.undoTime, onExpire: { withAnimation(.snappy) { photos.finishRemoval() } }) {
                Button("Undo") { withAnimation(.snappy) { photos.undoRemoval() } }
            }
            .id(removal.photo.id)
        }
    }
}
