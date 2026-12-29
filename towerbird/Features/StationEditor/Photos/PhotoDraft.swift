import Foundation
import Observation

struct PhotoForm: Codable, Equatable {
    var selectIds: [String] = []
    var removeIds: [String] = []
    var main: PhotoDraft.Ref?
    var added: [PhotoDraft.NewPhoto] = []
    var editedDetails: [String: PhotoDraft.Details] = [:]
}

@MainActor
@Observable
final class PhotoDraft {
    enum Ref: Hashable, Sendable, Codable {
        case location(String)
        case added(UUID)
        case uploaded(String)
    }

    struct NewPhoto: Identifiable, Equatable, Codable {
        let id: UUID
        // Only the name, the app's folder moves on updates
        let fileName: String
        var note = ""
        var takenAt: Date?

        var file: URL { SubmissionPhotoFiles.url(named: fileName) }
    }

    struct Details: Equatable, Codable {
        var note: String
        var takenAt: Date?
    }

    struct Removal: Equatable {
        let photo: NewPhoto
        let index: Int
        let wasMain: Bool
        let refusal: String?
    }

    let stationID: Int?
    let locationID: Int?
    private(set) var form = PhotoForm()
    private(set) var submissionID: String?
    private(set) var locationPhotos: LoadState<[Photo]> = .loading
    private(set) var uploadedPhotos: LoadState<[SubmissionPhoto]> = .loaded([])
    private(set) var expectedUploads = 0
    private(set) var storedPicks: SubmissionPhotoPicks?
    private(set) var removal: Removal?
    private(set) var refusals: [UUID: String] = [:]
    private(set) var deletedUploads = false
    var problems: [String] = []
    var isAdding = false

    init(stationID: Int?, locationID: Int?) {
        self.stationID = stationID
        self.locationID = locationID
    }

    var added: [NewPhoto] { form.added }
    var uploaded: [SubmissionPhoto]? { uploadedPhotos.value }

    func reopen(submissionID: String, picks: SubmissionPhotoPicks, expectedUploads: Int = 0) {
        self.submissionID = submissionID
        self.expectedUploads = expectedUploads
        storedPicks = picks
        form.selectIds = picks.selectIds
        form.removeIds = picks.removeIds
        form.main = picks.mainPhotoId.map(Ref.location)
        uploadedPhotos = .loading
    }

    func resumeSent(submissionID: String, arrived: Set<UUID>) {
        dropAdded(arrived)
        self.submissionID = submissionID
        storedPicks = picks
        uploadedPhotos = .loading
    }

    func attach(to submissionID: String) {
        self.submissionID = submissionID
        storedPicks = picks
    }

    func detach() {
        submissionID = nil
        storedPicks = nil
    }

    var needsLoading: Bool { locationPhotos.value == nil || (uploaded == nil && submissionID != nil) }

    func load(using service: TowerbirdService) async {
        async let location: Void = loadLocationPhotos(using: service)
        async let stored: Void = loadUploaded(using: service)
        _ = await (location, stored)
    }

    func loadLocationPhotos(using service: TowerbirdService) async {
        guard let locationID else {
            locationPhotos = .loaded([])
            return
        }
        locationPhotos = locationPhotos.retrying
        guard let result = await LoadState<[Photo]>.result(of: { try await service.photos(locationID: locationID) }) else { return }
        locationPhotos = locationPhotos.settled(by: result)
    }

    func loadUploaded(using service: TowerbirdService) async {
        guard uploaded == nil, let submissionID else { return }
        uploadedPhotos = .loading
        guard let result = await LoadState<[SubmissionPhoto]>.result(of: { try await service.submissionPhotos(submissionID) }) else { return }
        uploadedPhotos = uploadedPhotos.settled(by: result)
    }

    var count: Int { (uploaded?.count ?? 0) + form.added.count }

    var hasOwnPhotos: Bool {
        if !form.added.isEmpty { return true }
        guard let uploaded else { return expectedUploads > 0 }
        return !uploaded.isEmpty
    }

    var room: Int { max(0, SubmissionPhotoLimits.maxPhotos - count) }
    var canAdd: Bool { uploaded != nil && room > 0 && !isAdding }

    func isOnStation(_ photo: Photo) -> Bool {
        guard let stationID else { return false }
        return photo.selections?.contains { $0.stationId == stationID } == true
    }

    func isCurrentMain(_ photo: Photo) -> Bool {
        guard let stationID else { return false }
        return photo.selections?.contains { $0.stationId == stationID && $0.isMain == true } == true
    }

    func isShown(_ photo: Photo) -> Bool {
        form.selectIds.contains(photo.id) || (isOnStation(photo) && !form.removeIds.contains(photo.id))
    }

    func isRemoving(_ photo: Photo) -> Bool { form.removeIds.contains(photo.id) }

    private var hasUploadedMain: Bool { uploaded?.contains(where: \.isMain) == true }

    func isMain(_ photo: Photo) -> Bool {
        form.main == .location(photo.id) || (form.main == nil && !hasUploadedMain && isCurrentMain(photo) && isShown(photo))
    }

    func isMain(_ photo: NewPhoto) -> Bool { form.main == .added(photo.id) }

    func canChangeMain(_ photo: Photo) -> Bool { isShown(photo) && (!isMain(photo) || form.main == .location(photo.id)) }

    func isMain(_ photo: SubmissionPhoto) -> Bool { form.main == .uploaded(photo.id) || (form.main == nil && photo.isMain) }

    // The server takes `isMain` only as true, so a stored main can only be replaced
    func canUnsetMain(_ photo: SubmissionPhoto) -> Bool { form.main == .uploaded(photo.id) }

    var shownLocationCount: Int {
        (locationPhotos.value ?? []).count(where: isShown)
    }

    func toggle(_ photo: Photo) {
        let id = photo.id
        if !isOnStation(photo) {
            if let index = form.selectIds.firstIndex(of: id) {
                form.selectIds.remove(at: index)
                if form.main == .location(id) { form.main = nil }
            } else {
                form.selectIds.append(id)
            }
        } else if let index = form.removeIds.firstIndex(of: id) {
            form.removeIds.remove(at: index)
        } else {
            form.removeIds.append(id)
            form.selectIds.removeAll { $0 == id }
            if form.main == .location(id) { form.main = nil }
        }
    }

    func toggleMain(_ photo: Photo) {
        if isMain(photo) {
            if form.main == .location(photo.id) { form.main = nil }
        } else if isShown(photo) {
            form.main = isCurrentMain(photo) && !hasUploadedMain ? nil : .location(photo.id)
        }
    }

    func setMain(_ isOn: Bool, for ref: Ref) {
        if isOn {
            form.main = ref
        } else if form.main == ref {
            form.main = nil
        }
    }

    var picks: SubmissionPhotoPicks {
        var mainID: String?
        if case let .location(id) = form.main { mainID = id }
        return SubmissionPhotoPicks(selectIds: form.selectIds, removeIds: form.removeIds, mainPhotoId: mainID)
    }

    func changedPicks(for action: Submission.Action) -> SubmissionPhotoPicks? {
        guard let current = picks.allowed(for: action) else { return nil }
        guard let stored = storedPicks?.allowed(for: action) else { return current.isEmpty ? nil : current }
        return current.isSame(as: stored) ? nil : current
    }

    var photoEdits: [SubmissionPhotoEditRequest] {
        (uploaded ?? []).compactMap { photo in
            var edit = SubmissionPhotoEdit()
            if let details = form.editedDetails[photo.id] {
                let note = details.note.nonBlankValue
                if note != photo.note?.nonBlankValue { edit.note = ProposedValue(note) }
                if details.takenAt != photo.takenAt { edit.takenAt = ProposedValue(details.takenAt) }
            }
            edit.makesMain = form.main == .uploaded(photo.id) && !photo.isMain
            return edit.isEmpty ? nil : SubmissionPhotoEditRequest(photoID: photo.id, edit: edit)
        }
    }

    // Uploading a main photo clears the old one, so it goes last in case the batch fails
    var uploads: [SubmissionPhotoUpload] {
        let ordered = form.added.filter { !isMain($0) } + form.added.filter { isMain($0) }
        return ordered.map { photo in
            SubmissionPhotoUpload(key: photo.id, file: photo.file, note: photo.note.nonBlankValue, takenAt: photo.takenAt, isMain: isMain(photo))
        }
    }

    var changeCount: Int {
        var count = form.added.count + form.selectIds.count + form.removeIds.count + photoEdits.count
        if case let .location(id) = form.main, !form.selectIds.contains(id) { count += 1 }
        return count
    }

    var hasUnsentWork: Bool { !form.added.isEmpty || !photoEdits.isEmpty }

    func add(_ prepared: PreparedSubmissionPhoto) {
        guard room > 0 else {
            SubmissionPhotoFiles.remove(prepared.file)
            return
        }
        form.added.append(NewPhoto(id: UUID(), fileName: prepared.file.lastPathComponent, takenAt: prepared.takenAt))
    }

    func setNote(_ note: String, for id: UUID) {
        guard let index = form.added.firstIndex(where: { $0.id == id }) else { return }
        form.added[index].note = note.limited(toUTF16: SubmissionPhotoLimits.noteMaxLength)
    }

    func setTakenAt(_ date: Date?, for id: UUID) {
        guard let index = form.added.firstIndex(where: { $0.id == id }) else { return }
        form.added[index].takenAt = date
    }

    func details(of photo: SubmissionPhoto) -> Details {
        form.editedDetails[photo.id] ?? Details(note: photo.note ?? "", takenAt: photo.takenAt)
    }

    func setNote(_ note: String, for photo: SubmissionPhoto) {
        var details = details(of: photo)
        details.note = note.limited(toUTF16: SubmissionPhotoLimits.noteMaxLength)
        form.editedDetails[photo.id] = details
    }

    func setTakenAt(_ date: Date?, for photo: SubmissionPhoto) {
        var details = details(of: photo)
        details.takenAt = date
        form.editedDetails[photo.id] = details
    }

    func remove(_ id: UUID) {
        finishRemoval()
        guard let index = form.added.firstIndex(where: { $0.id == id }) else { return }
        let wasMain = form.main == .added(id)
        removal = Removal(photo: form.added.remove(at: index), index: index, wasMain: wasMain, refusal: refusals[id])
        if wasMain { form.main = nil }
        refusals[id] = nil
    }

    func undoRemoval() {
        guard let removal else { return }
        self.removal = nil
        guard room > 0 else {
            SubmissionPhotoFiles.remove(removal.photo.file)
            problems = [SubmissionPhotoMessages.tooMany]
            return
        }
        form.added.insert(removal.photo, at: min(removal.index, form.added.count))
        refusals[removal.photo.id] = removal.refusal
        if removal.wasMain, form.main == nil { form.main = .added(removal.photo.id) }
    }

    func finishRemoval() {
        guard let removal else { return }
        SubmissionPhotoFiles.remove(removal.photo.file)
        self.removal = nil
    }

    func deleteUploaded(_ photo: SubmissionPhoto, using service: TowerbirdService) async throws {
        guard let submissionID else { return }
        try await service.deleteSubmissionPhoto(submissionID, photoID: photo.id)
        if let uploaded { uploadedPhotos = .loaded(uploaded.filter { $0.id != photo.id }) }
        form.editedDetails[photo.id] = nil
        if form.main == .uploaded(photo.id) { form.main = nil }
        deletedUploads = true
    }

    func refuse(_ key: UUID, reason: String) {
        refusals[key] = reason
    }

    func settle(_ result: SubmissionPhotoSendResult, storing picks: SubmissionPhotoPicks?) {
        for photo in form.added where result.sentKeys.contains(photo.id) { refusals[photo.id] = nil }
        dropAdded(result.sentKeys)
        if let picks { storedPicks = picks }
        guard var stored = uploaded else { return }
        for request in result.sentEdits {
            guard let index = stored.firstIndex(where: { $0.id == request.photoID }) else { continue }
            if let note = request.edit.note { stored[index].note = note.value }
            if let takenAt = request.edit.takenAt { stored[index].takenAt = takenAt.value }
            if request.edit.makesMain {
                stored.indices.forEach { stored[$0].isMain = $0 == index }
                if form.main == .uploaded(request.photoID) { form.main = nil }
            }
            form.editedDetails[request.photoID] = nil
        }
        if result.uploadedPhotos.contains(where: \.isMain) { stored.indices.forEach { stored[$0].isMain = false } }
        let sentIDs = Set(result.uploadedPhotos.map(\.id))
        uploadedPhotos = .loaded(stored.filter { !sentIDs.contains($0.id) } + result.uploadedPhotos)
    }

    private func dropAdded(_ ids: Set<UUID>) {
        for photo in form.added where ids.contains(photo.id) { SubmissionPhotoFiles.remove(photo.file) }
        form.added.removeAll { ids.contains($0.id) }
        if case let .added(key) = form.main, ids.contains(key) { form.main = nil }
    }

    func clearFiles(except kept: Set<String>) {
        for photo in form.added where !kept.contains(photo.fileName) { SubmissionPhotoFiles.remove(photo.file) }
        finishRemoval()
    }

    func restore(_ restored: PhotoForm) {
        finishRemoval()
        let present = restored.added.filter { SubmissionPhotoFiles.exists(named: $0.fileName) }
        let presentIDs = Set(present.map(\.id))
        for photo in form.added where !presentIDs.contains(photo.id) { SubmissionPhotoFiles.remove(photo.file) }
        var next = restored
        next.added = present
        if case let .added(key) = restored.main, !presentIDs.contains(key) { next.main = nil }
        form = next
    }
}
