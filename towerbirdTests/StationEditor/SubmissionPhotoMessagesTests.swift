import Foundation
import Testing
@testable import towerbird

@Suite
struct SubmissionPhotoMessagesTests {
    private func refusal(_ status: Int, _ code: String?, _ text: String? = nil) -> APIError {
        .http(status: status, code: code, message: .init(text: text, host: "h"))
    }

    @Test func aSizeRefusalIsTooLargeAndRefusesThePhoto() {
        let byServer = refusal(400, "BAD_REQUEST", "File too large (max 20 MB)")
        let byProxy = refusal(413, nil)

        #expect(SubmissionPhotoMessages.reason(for: byServer) == "This photo is too large (max 20 MB).")
        #expect(SubmissionPhotoMessages.reason(for: byProxy) == "This photo is too large (max 20 MB).")
        #expect(SubmissionPhotoMessages.refusesPhoto(byServer))
        #expect(SubmissionPhotoMessages.refusesPhoto(byProxy))
    }

    @Test func tooManyPhotosIsReadFromTheServersText() {
        let error = refusal(400, "BAD_REQUEST", "Maximum 10 photos per submission")

        #expect(SubmissionPhotoMessages.reason(for: error) == "A submission can have up to 10 photos.")
        #expect(!SubmissionPhotoMessages.refusesPhoto(error))
    }

    @Test func aSmallOrBlurryPhotoIsRefusedByItsCode() {
        let small = refusal(400, "PHOTO_TOO_SMALL", "Photo resolution is too low. Use an image at least 640 by 480 pixels.")
        let blurry = refusal(400, "PHOTO_TOO_BLURRY", "Photo is too blurry. Please use a clearer image.")

        #expect(SubmissionPhotoMessages.reason(for: small) == "This photo is too small or too narrow. Use one at least 640 x 480 px.")
        #expect(SubmissionPhotoMessages.reason(for: blurry) == "This photo is too blurry. Use a sharper one.")
        #expect(SubmissionPhotoMessages.refusesPhoto(small))
        #expect(SubmissionPhotoMessages.refusesPhoto(blurry))
    }

    @Test func turnedOffUploadsKeepThePhoto() {
        let error = refusal(403, "FEATURE_DISABLED")

        #expect(SubmissionPhotoMessages.reason(for: error) == "Photo uploads are turned off right now.")
        #expect(!SubmissionPhotoMessages.refusesPhoto(error))
    }

    @Test func anyOtherFailureKeepsItsOwnDescription() {
        let server = refusal(500, nil, "Internal error")
        let offline = APIError.transport("offline")

        #expect(SubmissionPhotoMessages.reason(for: server) == server.localizedDescription)
        #expect(SubmissionPhotoMessages.reason(for: offline) == offline.localizedDescription)
        #expect(!SubmissionPhotoMessages.refusesPhoto(server))
        #expect(!SubmissionPhotoMessages.refusesPhoto(offline))
    }
}
