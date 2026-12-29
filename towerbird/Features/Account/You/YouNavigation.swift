import SwiftUI

@MainActor
@Observable
final class YouNavigation {
    let pages = PageStack()
    private(set) var submissionsRevision = 0

    @ObservationIgnored var onSubmissionEdited: @MainActor () -> Void = {}
    @ObservationIgnored var onSubmissionWithdrawn: @MainActor (_ id: String) -> Void = { _ in }

    func openServerSettings() {
        pages.path = [.settings(.settings), .settings(.server)]
    }

    func openMySubmissions() {
        submissionsRevision += 1
        pages.path = [.you(.submissions)]
    }
}
