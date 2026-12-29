import Observation

@MainActor
@Observable
final class SubmissionPage {
    var submission = LoadState<Submission>.loading
    var editor: SubmissionEditor?
    private(set) var savedCount = 0

    func didSave() {
        savedCount += 1
    }
}
