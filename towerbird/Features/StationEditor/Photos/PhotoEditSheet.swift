import SwiftUI

struct PhotoEditSheet: View {
    let ref: PhotoDraft.Ref
    let photos: PhotoDraft
    let panel: PhotoPanel

    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingDelete = false
    @State private var isDeleting = false
    @State private var deleteError: String?

    var body: some View {
        NavigationStack {
            Form {
                switch ref {
                case let .added(id):
                    if let photo = photos.added.first(where: { $0.id == id }) {
                        newPhotoRows(photo)
                    }
                case let .uploaded(id):
                    if let photo = photos.uploaded?.first(where: { $0.id == id }) {
                        uploadedPhotoRows(photo)
                    }
                case .location:
                    EmptyView()
                }
            }
            .navigationTitle("Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
            }
        }
    }

    @ViewBuilder
    private func newPhotoRows(_ photo: PhotoDraft.NewPhoto) -> some View {
        preview(photo.file)
        noteSection(photo.note) { photos.setNote($0, for: photo.id) }
        Section {
            TakenAtRow(date: photo.takenAt) { photos.setTakenAt($0, for: photo.id) }
            Toggle("Main photo", isOn: Binding(get: { photos.isMain(photo) }, set: { photos.setMain($0, for: .added(photo.id)) }))
        }
        if let refusal = photos.refusals[photo.id] {
            Section {
                Label(refusal, systemImage: "exclamationmark.circle.fill")
                    .foregroundStyle(.red)
            }
        }
        Section {
            Button("Remove Photo", systemImage: "trash", role: .destructive) {
                photos.remove(photo.id)
                dismiss()
            }
            .foregroundStyle(.red)
        }
    }

    @ViewBuilder
    private func uploadedPhotoRows(_ photo: SubmissionPhoto) -> some View {
        let values = photos.details(of: photo)
        preview(photo.displayURL)
        noteSection(values.note) { photos.setNote($0, for: photo) }
        Section {
            TakenAtRow(date: values.takenAt) { photos.setTakenAt($0, for: photo) }
            Toggle("Main photo", isOn: Binding(get: { photos.isMain(photo) }, set: { photos.setMain($0, for: .uploaded(photo.id)) }))
                .disabled(photos.isMain(photo) && !photos.canUnsetMain(photo))
        } footer: {
            Text("Note, date and main photo are saved with the submission.")
        }
        Section {
            Button("Delete Photo", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                .foregroundStyle(isDeleting ? Color.secondary : .red)
                .disabled(isDeleting)
                .confirmationDialog("Delete This Photo?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                    Button("Delete Photo", role: .destructive) {
                        isDeleting = true
                        Task {
                            defer { isDeleting = false }
                            do {
                                try await panel.delete(photo, from: photos, service: app.service)
                                dismiss()
                            } catch {
                                deleteError = SubmissionPhotoMessages.reason(for: error)
                            }
                        }
                    }
                } message: {
                    Text("The photo will be deleted for good. You can't undo this.")
                }
                .errorAlert($deleteError, title: "Couldn't Delete Photo")
        }
    }

    private func preview(_ url: URL?) -> some View {
        Section {
            RemoteImage(url: url, pointSize: 400, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 260)
                .accessibilityHidden(true)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
    }

    private func noteSection(_ note: String, set: @escaping (String) -> Void) -> some View {
        Section {
            TextField("Add a note…", text: Binding(get: { note }, set: set), axis: .vertical)
                .lineLimit(2...4)
        } header: {
            Text("Note")
        } footer: {
            HStack {
                Spacer()
                LengthCounter(text: note, limit: SubmissionPhotoLimits.noteMaxLength)
            }
        }
    }
}

private struct TakenAtRow: View {
    let date: Date?
    let set: (Date?) -> Void

    var body: some View {
        Toggle("Date taken", isOn: Binding(get: { date != nil }, set: { set($0 ? PhotoEncoder.latestTakenAt() : nil) }))
        if let date {
            DatePicker("Date", selection: Binding(get: { date }, set: { set(Self.picked($0, keeping: date)) }), in: ...Date.now, displayedComponents: .date)
        }
    }

    // Noon, so no time zone moves the day, but never later than the server's clock allows
    private static func picked(_ day: Date, keeping current: Date) -> Date {
        let calendar = Calendar.current
        if calendar.isDate(day, inSameDayAs: current) { return current }
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        return min(noon, PhotoEncoder.latestTakenAt())
    }
}
