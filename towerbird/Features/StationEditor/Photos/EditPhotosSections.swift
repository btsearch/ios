import SwiftUI

struct EditPhotosSections: View {
    let photos: PhotoDraft
    let panel: PhotoPanel
    let isEditable: Bool

    @Environment(AppModel.self) private var app

    var body: some View {
        if photos.locationID != nil {
            locationSection
        }
        newPhotosSection
    }

    @ViewBuilder
    private var locationSection: some View {
        switch photos.locationPhotos {
        case .loading:
            Section("Photos already at this location") {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        case let .failed(message):
            Section("Photos already at this location") {
                Text(message)
                    .foregroundStyle(.secondary)
                Button("Try Again") { Task { await photos.loadLocationPhotos(using: app.service) } }
            }
        case let .loaded(list) where !list.isEmpty:
            Section {
                PhotoTileGrid {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, photo in
                        LocationPhotoTile(photo: photo, number: index + 1, photos: photos) {
                            panel.open(list.map { PhotoViewer.Item(photo: $0, context: photos.stationID.map(PhotoViewer.Context.station), operatorName: { app.catalog.operatorName($0) }) }, at: index)
                        }
                    }
                }
                .disabled(!isEditable)
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    Text("Photos already at this location")
                    Spacer(minLength: 8)
                    Text("(\(photos.shownLocationCount)/\(list.count) selected)")
                        .textCase(nil)
                        .monospacedDigit()
                        .accessibilityLabel(Text("\(photos.shownLocationCount) of \(list.count) selected"))
                }
            }
        case .loaded:
            EmptyView()
        }
    }

    private var newPhotosSection: some View {
        Section {
            switch photos.uploadedPhotos {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
            case let .failed(message):
                Text(message)
                    .foregroundStyle(.secondary)
                Button("Try Again") { Task { await photos.loadUploaded(using: app.service) } }
            case let .loaded(uploaded):
                if photos.count == 0 {
                    emptyState
                } else {
                    grid(uploaded)
                }
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                photos.locationID == nil ? Text("Photos") : Text("New photos in this submission")
                Spacer(minLength: 8)
                Text(verbatim: "\(photos.count)/\(SubmissionPhotoLimits.maxPhotos)")
                    .monospacedDigit()
                    .accessibilityLabel(Text("\(photos.count) of \(SubmissionPhotoLimits.maxPhotos) photos"))
            }
        } footer: {
            footer
        }
        .disabled(!isEditable)
    }

    private func grid(_ uploaded: [SubmissionPhoto]) -> some View {
        PhotoTileGrid {
            ForEach(Array(uploaded.enumerated()), id: \.element.id) { index, photo in
                UploadedPhotoTile(photo: photo, number: index + 1, photos: photos) { panel.edit(.uploaded(photo.id)) }
            }
            ForEach(Array(photos.added.enumerated()), id: \.element.id) { index, photo in
                NewPhotoTile(photo: photo, number: uploaded.count + index + 1, photos: photos) { panel.edit(.added(photo.id)) }
            }
            if photos.room > 0 {
                AddPhotoMenu(photos: photos, panel: panel) {
                    AddPhotoTileLabel(isAdding: photos.isAdding)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.title)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text("No photos yet")
                .foregroundStyle(.secondary)
            AddPhotoMenu(photos: photos, panel: panel) {
                Label("Upload First Photo", systemImage: "plus")
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(problemLines, id: \.self) { line in
                Text(line)
                    .foregroundStyle(.red)
            }
            if photos.count > 0 {
                Text("**Photo tip.** To use these photos on other stations here, wait until this submission is approved, then select them there.")
            }
            Text("Up to \(SubmissionPhotoLimits.maxPhotos) photos. At least \(SubmissionPhotoLimits.minLongSide) x \(SubmissionPhotoLimits.minShortSide) px.")
        }
    }

    private var problemLines: [String] {
        let refusals = photos.added.compactMap { photos.refusals[$0.id] }
        let limit = photos.room == 0 ? [SubmissionPhotoMessages.tooMany] : []
        return (photos.problems + refusals + limit).uniqued()
    }
}
