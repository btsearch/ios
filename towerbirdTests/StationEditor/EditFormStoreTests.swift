import Foundation
import Testing
@testable import towerbird

struct EditFormStoreTests {
    private let root = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    private var forms: URL { root.appending(path: "forms", directoryHint: .isDirectory) }
    private var photos: URL { root.appending(path: "photos", directoryHint: .isDirectory) }

    private func makeFolders() throws {
        for folder in [forms, photos] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
    }

    private func names(in folder: URL) throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)))
    }

    @MainActor
    private func form(naming photo: String) throws -> Data {
        let base = StationDraft(newStationWith: EditConventions(country: nil, operator: nil), operatorID: nil).snapshot
        var edited = base
        edited.photos.added = [PhotoDraft.NewPhoto(id: UUID(), fileName: photo)]
        return try JSONEncoder().encode(KeptForm(base: base, edited: edited, sent: nil, sendKeys: [:], origin: nil))
    }

    @Test @MainActor func theSweepKeepsOnlyLiveFormsAndThePhotosTheyName() throws {
        try makeFolders()
        defer { try? FileManager.default.removeItem(at: root) }
        for photo in ["live.jpg", "expired.jpg", "unnamed.jpg"] { try Data().write(to: photos.appending(path: photo)) }
        try form(naming: "live.jpg").write(to: forms.appending(path: "live.json"))
        try Data(#"{"version":1}"#.utf8).write(to: forms.appending(path: "older.json"))
        let expired = forms.appending(path: "expired.json")
        try form(naming: "expired.jpg").write(to: expired)
        try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-EditFormStore.maxAge - 60)], ofItemAtPath: expired.path(percentEncoded: false))

        EditFormStore.sweep([forms], photos: photos, startedAt: .now.addingTimeInterval(1))

        #expect(try names(in: forms) == ["live.json"])
        #expect(try names(in: photos) == ["live.jpg"])
    }

    @Test func aPhotoAddedAfterTheSweepBeganStays() throws {
        try makeFolders()
        defer { try? FileManager.default.removeItem(at: root) }
        try Data().write(to: photos.appending(path: "new.jpg"))

        EditFormStore.sweep([forms], photos: photos, startedAt: .now.addingTimeInterval(-60))

        #expect(try names(in: photos) == ["new.jpg"])
    }
}
