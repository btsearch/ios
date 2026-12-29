import PhotosUI
import SwiftUI

@MainActor
@Observable
final class PhotoPanel {
    struct Editing: Identifiable {
        let ref: PhotoDraft.Ref
        var id: PhotoDraft.Ref { ref }
    }

    var viewerItems: [PhotoViewer.Item] = []
    var viewerIndex: Int?
    var editing: Editing?
    var isTakingPhoto = false
    var isPickingPhotos = false
    var message: String?

    static var hasCamera: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func open(_ items: [PhotoViewer.Item], at index: Int) {
        viewerItems = items
        viewerIndex = index
    }

    func edit(_ ref: PhotoDraft.Ref) {
        editing = Editing(ref: ref)
    }

    func add(_ items: [PhotosPickerItem], to photos: PhotoDraft) async {
        guard !items.isEmpty else { return }
        photos.isAdding = true
        defer { photos.isAdding = false }
        var problems: [String] = []
        for item in items {
            guard photos.room > 0 else {
                problems.append(SubmissionPhotoMessages.tooMany)
                break
            }
            guard let data = try? await item.loadTransferable(type: Data.self) else {
                problems.append(SubmissionPhotoProblem.unreadable.message)
                continue
            }
            switch await SubmissionPhotoFiles.prepare(data) {
            case let .success(prepared): photos.add(prepared)
            case let .failure(problem): problems.append(problem.message)
            }
        }
        photos.problems = problems.uniqued()
    }

    func add(captured image: UIImage, metadata: [String: Any]?, to photos: PhotoDraft) async {
        photos.isAdding = true
        defer { photos.isAdding = false }
        let taken = (metadata as NSDictionary?).flatMap { $0 as? [CFString: Any] }.flatMap { PhotoEncoder.takenAt(in: $0) } ?? PhotoEncoder.latestTakenAt()
        switch await SubmissionPhotoFiles.prepare(captured: image, takenAt: taken) {
        case let .success(prepared):
            photos.problems = []
            photos.add(prepared)
        case let .failure(problem):
            photos.problems = [problem.message]
        }
    }

    func delete(_ photo: SubmissionPhoto, from photos: PhotoDraft, service: TowerbirdService) async throws {
        try await photos.deleteUploaded(photo, using: service)
        message = String(localized: "Photo deleted")
    }
}

extension View {
    func photoPanel(_ panel: PhotoPanel, photos: PhotoDraft) -> some View {
        modifier(PhotoPanelPresentation(panel: panel, photos: photos))
    }
}

private struct PhotoPanelPresentation: ViewModifier {
    @Bindable var panel: PhotoPanel
    let photos: PhotoDraft

    @State private var pickerItems: [PhotosPickerItem] = []

    func body(content: Content) -> some View {
        content
            .sheet(item: $panel.editing) { editing in
                PhotoEditSheet(ref: editing.ref, photos: photos, panel: panel)
                    .editorSheetSize()
            }
            .fullScreenCover(isPresented: $panel.isTakingPhoto) {
                CameraCapture { image, metadata in
                    Task { await panel.add(captured: image, metadata: metadata, to: photos) }
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $panel.isPickingPhotos, selection: $pickerItems, maxSelectionCount: max(1, photos.room), selectionBehavior: .ordered, matching: .images, preferredItemEncoding: .current)
            .onChange(of: pickerItems) { _, items in
                guard !items.isEmpty else { return }
                pickerItems = []
                Task { await panel.add(items, to: photos) }
            }
            .photoViewer(index: $panel.viewerIndex) { panel.viewerItems }
            .toast($panel.message)
    }
}
