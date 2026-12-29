import Observation

@MainActor
@Observable
final class SubmissionListPage {
    var newStation: NewStationEditor?
    var editor: SubmissionEditor?
}
