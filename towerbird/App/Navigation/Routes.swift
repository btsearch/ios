import SwiftUI

enum AppRoute: Hashable {
    case station(StationTarget)
    case comment(id: Comment.ID, stationID: Int)
    case history(StationHistoryRoute)
    case terrain(TerrainRoute)
    case emfReports(EMFReportsRoute)
    case emfAntennas(EMFAntennasRoute)
    case cell(MeasuredCellSubject)
    case user(username: String)
    case list(UserList)
    case submission(Submission)
    case you(YouRoute)
    case settings(SettingsRoute)

    // In a wide window Settings are part of the You list
    var isInListColumn: Bool { self == .settings(.settings) }

    var pagesInListColumn: [AppRoute] {
        guard case .settings = self, !isInListColumn else { return [] }
        return [.settings(.settings)]
    }
}

extension NavigationLink where Destination == Never {
    init(route: AppRoute, @ViewBuilder label: () -> Label) {
        self.init(value: route, label: label)
    }
}

struct AppRoutePage: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case let .station(target): StationScreen(target: target)
        case let .comment(id, stationID): StationScreen(target: .database(stationID), commentID: id)
        case let .history(route): HistoryView(route: route)
        case let .terrain(route): TerrainView(route: route)
        case let .emfReports(route): EMFReportsView(route: route)
        case let .emfAntennas(route): EMFAntennasView(route: route)
        case let .cell(subject): MeasuredCellPage(subject: subject)
        case let .user(username): ProfileView(username: username)
        case let .list(list): ListDetailView(list: list)
        case let .submission(submission): ListedSubmissionView(submission: submission)
        case let .you(route): YouPage(route: route)
        case let .settings(route): SettingsPage(route: route)
        }
    }
}
