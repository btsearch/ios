import Foundation
import Testing
@testable import towerbird

@Suite @MainActor
struct PhotoDraftTests {
    private let photos = PhotoDraft(stationID: 1, locationID: 501)

    private func add(_ count: Int) -> [UUID] {
        for _ in 0..<count {
            photos.add(PreparedSubmissionPhoto(file: SubmissionPhotoFiles.url(named: "photo-\(UUID().uuidString).jpg"), takenAt: nil))
        }
        return photos.added.suffix(count).map(\.id)
    }

    private func upload(_ uploaded: [SubmissionPhoto]) {
        photos.settle(SubmissionPhotoSendResult(uploadedPhotos: uploaded), storing: nil)
    }

    @Test func deselectingAPhotoAlsoUnsetsItAsMain() {
        let photo = PhotoFixtures.atLocation("p1")
        photos.toggle(photo)
        photos.toggleMain(photo)
        #expect(photos.picks == SubmissionPhotoPicks(selectIds: ["p1"], mainPhotoId: "p1"))

        photos.toggle(photo)

        #expect(photos.picks.isEmpty)
    }

    @Test func aPhotoOnTheStationIsRemovedInsteadOfDeselected() {
        let photo = PhotoFixtures.atLocation("p1", onStation: 1, isMain: true)
        photos.toggle(photo)
        #expect(photos.picks == SubmissionPhotoPicks(removeIds: ["p1"]))
        #expect(!photos.isMain(photo))

        photos.toggle(photo)

        #expect(photos.picks.isEmpty)
        #expect(photos.isMain(photo))
    }

    @Test func goingBackToTheStationsMainPhotoIsNoChange() {
        let current = PhotoFixtures.atLocation("p1", onStation: 1, isMain: true)
        let other = PhotoFixtures.atLocation("p2", onStation: 1)
        photos.toggleMain(other)
        #expect(photos.isMain(other))
        #expect(!photos.isMain(current))

        photos.toggleMain(current)

        #expect(photos.isMain(current))
        #expect(photos.picks.isEmpty)
    }

    @Test func theMainPhotoIsUploadedLast() {
        let ids = add(3)
        photos.setMain(true, for: .added(ids[0]))

        #expect(photos.uploads.map(\.key) == [ids[1], ids[2], ids[0]])
        #expect(photos.uploads.map(\.isMain) == [false, false, true])
    }

    @Test func picksAreSentOnlyWhenTheyDifferFromTheStoredOnes() {
        photos.reopen(submissionID: "s1", picks: SubmissionPhotoPicks(selectIds: ["p1", "p2"]))
        let photo = PhotoFixtures.atLocation("p1")

        photos.toggle(photo)
        #expect(photos.changedPicks(for: .update) == SubmissionPhotoPicks(selectIds: ["p2"]))

        photos.toggle(photo)
        #expect(photos.picks.selectIds == ["p2", "p1"])
        #expect(photos.changedPicks(for: .update) == nil)
    }

    @Test func savedPhotoEditsAreNotSentAgain() {
        upload([PhotoFixtures.uploaded("u1", isMain: true), PhotoFixtures.uploaded("u2")])
        photos.setNote("Mast", for: PhotoFixtures.uploaded("u2"))
        photos.setMain(true, for: .uploaded("u2"))
        #expect(photos.photoEdits.map(\.photoID) == ["u2"])

        photos.settle(SubmissionPhotoSendResult(sentEdits: photos.photoEdits), storing: nil)

        #expect(photos.photoEdits.isEmpty)
        #expect(photos.uploaded?.map(\.isMain) == [false, true])
        #expect(photos.uploaded?.last?.note == "Mast")
    }

    @Test func onlyThePhotosThatDidNotArriveAreLeftToSend() {
        upload([PhotoFixtures.uploaded("u1", isMain: true)])
        let ids = add(2)
        photos.setMain(true, for: .added(ids[0]))
        photos.refuse(ids[1], reason: "Too blurry")

        photos.settle(SubmissionPhotoSendResult(sentKeys: [ids[0]], uploadedPhotos: [PhotoFixtures.uploaded("u2", isMain: true)]), storing: nil)

        #expect(photos.uploads.map(\.key) == [ids[1]])
        #expect(photos.refusals == [ids[1]: "Too blurry"])
        #expect(photos.form.main == nil)
        #expect(photos.uploaded?.map(\.isMain) == [false, true])
    }

    @Test func aRestoredPhotoWhoseFileIsGoneIsLeftOut() throws {
        let present = try PhotoFixtures.stored()
        defer { SubmissionPhotoFiles.remove(present.file) }
        let gone = PhotoDraft.NewPhoto(id: UUID(), fileName: "photo-\(UUID().uuidString).jpg")

        photos.restore(PhotoForm(selectIds: ["p1"], main: .added(gone.id), added: [gone, present]))

        #expect(photos.added == [present])
        #expect(photos.form.main == nil)
        #expect(photos.form.selectIds == ["p1"])
    }

    @Test func aMainPhotoTheServerAnswersAgainStaysMain() {
        upload([PhotoFixtures.uploaded("u1", isMain: true)])

        upload([PhotoFixtures.uploaded("u1", isMain: true)])

        #expect(photos.uploaded?.map(\.id) == ["u1"])
        #expect(photos.uploaded?.first?.isMain == true)
    }
}
