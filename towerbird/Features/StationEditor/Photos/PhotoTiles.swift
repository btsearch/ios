import SwiftUI

extension Shape where Self == RoundedRectangle {
    static var photoTile: RoundedRectangle { RoundedRectangle(cornerRadius: 10, style: .continuous) }
}

struct PhotoTileGrid<Content: View>: View {
    @ViewBuilder let content: Content

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            content
        }
        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
    }
}

private struct PhotoTileImage: View {
    let url: URL?
    var isDimmed = false
    var isFlagged = false

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { RemoteImage(url: url, pointSize: 130).opacity(isDimmed ? 0.4 : 1) }
            .clipShape(.photoTile)
            .overlay {
                if isFlagged {
                    RoundedRectangle.photoTile.strokeBorder(Color.red, lineWidth: 3)
                }
            }
            .contentShape(.photoTile)
    }
}

private struct MainStar: View {
    let isMain: Bool
    var action: (() -> Void)?

    var body: some View {
        let mark = MainPhotoMark(isMain: isMain, size: .tile)
        if let action {
            Button(action: action) {
                mark.frame(width: 44, height: 44, alignment: .topLeading).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)
        } else if isMain {
            mark.accessibilityHidden(true)
        }
    }
}

private enum MainPhotoAction {
    static func title(isMain: Bool) -> LocalizedStringKey {
        isMain ? "Unset as Main" : "Set as Main"
    }

    static func symbol(isMain: Bool) -> String {
        isMain ? "star.slash" : "star"
    }
}

private enum PhotoTileText {
    static func label(number: Int, author: String?, date: Date?, note: String?) -> String {
        .commaJoined(String(localized: "Photo \(number)"), author, date.map(Formatting.shortDate), note)
    }
}

struct LocationPhotoTile: View {
    let photo: Photo
    let number: Int
    let photos: PhotoDraft
    let open: () -> Void

    var body: some View {
        let isShown = photos.isShown(photo)
        let isRemoving = photos.isRemoving(photo)
        let isMain = photos.isMain(photo)
        ZStack(alignment: .topLeading) {
            Button { photos.toggle(photo) } label: {
                PhotoTileImage(url: photo.thumbURL, isDimmed: isRemoving || !isShown, isFlagged: isRemoving)
                    .overlay(alignment: .topTrailing) { mark(isShown: isShown, isRemoving: isRemoving) }
            }
            .buttonStyle(.plain)
            if photos.canChangeMain(photo) {
                MainStar(isMain: isMain) { photos.toggleMain(photo) }
            } else if isShown {
                MainStar(isMain: isMain)
            }
        }
        .contextMenu {
            Button("Open Photo", systemImage: "arrow.up.left.and.arrow.down.right", action: open)
            if photos.canChangeMain(photo) {
                Button(MainPhotoAction.title(isMain: isMain), systemImage: MainPhotoAction.symbol(isMain: isMain)) { photos.toggleMain(photo) }
            }
            Button(toggleTitle(isShown: isShown, isRemoving: isRemoving), systemImage: isShown ? "minus.circle" : "checkmark.circle") { photos.toggle(photo) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PhotoTileText.label(number: number, author: photo.author?.displayName, date: photo.takenAt ?? photo.createdAt, note: photo.note))
        .accessibilityValue(value(isShown: isShown, isRemoving: isRemoving, isMain: isMain))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { photos.toggle(photo) }
        .accessibilityActions {
            Button("Open Photo", action: open)
            if photos.canChangeMain(photo) {
                Button(MainPhotoAction.title(isMain: isMain)) { photos.toggleMain(photo) }
            }
        }
    }

    private func toggleTitle(isShown: Bool, isRemoving: Bool) -> LocalizedStringKey {
        if isRemoving { return "Cancel Removal" }
        if isShown { return photos.isOnStation(photo) ? "Remove from Station" : "Deselect" }
        return "Select"
    }

    private func value(isShown: Bool, isRemoving: Bool, isMain: Bool) -> String {
        if isRemoving { return String(localized: "To be removed") }
        guard isShown else { return String(localized: "Not selected") }
        return isMain ? String(localized: "Selected, main photo") : String(localized: "Selected")
    }

    @ViewBuilder
    private func mark(isShown: Bool, isRemoving: Bool) -> some View {
        Group {
            if isRemoving {
                Image(systemName: "xmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .red)
            } else if isShown {
                Image(systemName: "checkmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color.accentColor)
            } else {
                Image(systemName: "circle")
                    .foregroundStyle(.white)
                    .background(Color.black.opacity(0.25), in: .circle)
            }
        }
        .font(.title3)
        .shadow(color: .black.opacity(0.3), radius: 2)
        .padding(6)
    }
}

struct NewPhotoTile: View {
    let photo: PhotoDraft.NewPhoto
    let number: Int
    let photos: PhotoDraft
    let edit: () -> Void

    var body: some View {
        let isMain = photos.isMain(photo)
        let refusal = photos.refusals[photo.id]
        ZStack(alignment: .topLeading) {
            Button(action: edit) {
                PhotoTileImage(url: photo.file, isFlagged: refusal != nil)
                    .overlay(alignment: .bottomTrailing) {
                        if refusal != nil {
                            Image(systemName: "exclamationmark.circle.fill")
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .red)
                                .font(.title3)
                                .padding(6)
                        }
                    }
            }
            .buttonStyle(.plain)
            MainStar(isMain: isMain) { toggleMain() }
        }
        .contextMenu {
            Button("Edit", systemImage: "pencil", action: edit)
            Button(MainPhotoAction.title(isMain: isMain), systemImage: MainPhotoAction.symbol(isMain: isMain)) { toggleMain() }
            Button("Remove", systemImage: "trash", role: .destructive) { photos.remove(photo.id) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PhotoTileText.label(number: number, author: nil, date: photo.takenAt, note: photo.note))
        .accessibilityValue(String.commaJoined(isMain ? String(localized: "Main photo") : nil, refusal))
        .accessibilityHint("Edits the photo.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { edit() }
        .accessibilityAction(named: Text(MainPhotoAction.title(isMain: isMain))) { toggleMain() }
        .accessibilityAction(named: Text("Remove")) { photos.remove(photo.id) }
    }

    private func toggleMain() {
        photos.setMain(!photos.isMain(photo), for: .added(photo.id))
    }
}

struct UploadedPhotoTile: View {
    let photo: SubmissionPhoto
    let number: Int
    let photos: PhotoDraft
    let edit: () -> Void

    var body: some View {
        let isMain = photos.isMain(photo)
        let values = photos.details(of: photo)
        Button(action: edit) {
            PhotoTileImage(url: photo.thumbURL)
                .overlay(alignment: .topLeading) { MainStar(isMain: isMain) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PhotoTileText.label(number: number, author: nil, date: values.takenAt, note: values.note))
        .accessibilityValue(isMain ? String(localized: "Main photo") : "")
        .accessibilityHint("Edits the photo.")
    }
}

struct AddPhotoTileLabel: View {
    let isAdding: Bool

    var body: some View {
        RoundedRectangle.photoTile
            .fill(Color(uiColor: .tertiarySystemFill))
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if isAdding {
                    ProgressView()
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.title2)
                        Text("Add Photo")
                            .font(.caption)
                    }
                    .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(.rect)
    }
}

struct AddPhotoMenu<Content: View>: View {
    let photos: PhotoDraft
    let panel: PhotoPanel
    @ViewBuilder let label: Content

    var body: some View {
        Group {
            if PhotoPanel.hasCamera {
                Menu {
                    Button("Take Photo", systemImage: "camera") { panel.isTakingPhoto = true }
                    Button("Choose Photos", systemImage: "photo.on.rectangle") { panel.isPickingPhotos = true }
                } label: {
                    label
                }
            } else {
                Button { panel.isPickingPhotos = true } label: { label }
            }
        }
        .disabled(!photos.canAdd)
    }
}
