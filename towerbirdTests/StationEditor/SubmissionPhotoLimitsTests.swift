import Testing
@testable import towerbird

struct SubmissionPhotoLimitsTests {
    @Test func aThinPanoramaIsCheckedAtTheSizeTheServerKeeps() {
        #expect(!SubmissionPhotoLimits.isLargeEnough(width: 12000, height: 900))
        #expect(!SubmissionPhotoLimits.isLargeEnough(width: 4096, height: 900))
        #expect(SubmissionPhotoLimits.isLargeEnough(width: 4096, height: 960))
        #expect(SubmissionPhotoLimits.isLargeEnough(width: 960, height: 4096))
        #expect(!SubmissionPhotoLimits.isLargeEnough(width: 600, height: 480))
    }
}
