import SwiftUI

enum StationAccountAction: Hashable {
    case list(isListed: Bool)
    case watch(StationFollowing.Watch)

    var title: LocalizedStringKey {
        switch self {
        case let .list(isListed): isListed ? "In a List" : "Add to List"
        case .watch(.known(isWatched: true)): "Watching"
        case .watch(.failed): "Check Watch"
        case .watch: "Watch"
        }
    }

    var systemImage: String {
        switch self {
        case let .list(isListed): isListed ? "bookmark.fill" : "bookmark"
        case .watch(.known(isWatched: true)): "bell.fill"
        case .watch(.failed): "exclamationmark.arrow.circlepath"
        case .watch: "bell"
        }
    }

    @MainActor
    static func offered(in app: AppModel) -> [StationAccountAction] {
        guard app.auth.isSignedIn else { return [] }
        return (app.offers(.lists) ? [.list(isListed: false)] : []) + [.watch(.unknown)]
    }
}

struct StationAccountButtons<ButtonLabel: View>: View {
    let following: StationFollowing
    @Binding var isAddingToList: Bool
    let failed: (String) -> Void
    @ViewBuilder let label: (StationAccountAction) -> ButtonLabel

    @Environment(AppModel.self) private var app

    var body: some View {
        let target = following.target
        ForEach(StationAccountAction.offered(in: app), id: \.self) { action in
            switch action {
            case .list:
                AddToListMenu(target: target, isPresented: $isAddingToList) {
                    label(.list(isListed: app.lists.isListed(target)))
                }
                .task { await app.lists.prefetchMembership(of: target) }
            case .watch:
                StationWatchButton(following: following, failed: failed) { label(.watch(following.watch)) }
                    .task(id: app.auth.me?.id) { await following.load(service: app.service, account: app.auth.me?.id) }
            }
        }
    }
}

struct StationAccountMenu<ButtonLabel: View>: View {
    let following: StationFollowing
    @Binding var isAddingToList: Bool
    let failed: (String) -> Void
    @ViewBuilder let label: () -> ButtonLabel

    @Environment(AppModel.self) private var app

    var body: some View {
        let target = following.target
        Menu {
            ForEach(StationAccountAction.offered(in: app), id: \.self) { action in
                switch action {
                case .list:
                    let action = StationAccountAction.list(isListed: app.lists.isListed(target))
                    Button(action.title, systemImage: action.systemImage) { isAddingToList = true }
                case .watch:
                    let action = StationAccountAction.watch(following.watch)
                    StationWatchButton(following: following, failed: failed) {
                        Label(action.title, systemImage: action.systemImage)
                    }
                }
            }
        } label: {
            label()
        }
        .menuStyle(.button)
        .menuOrder(.fixed)
        .sheet(isPresented: $isAddingToList) {
            AddToListSheet(target: target)
                .presentationDetents([.medium, .large])
        }
        .task { if app.offers(.lists) { await app.lists.prefetchMembership(of: target) } }
        .task(id: app.auth.me?.id) { await following.load(service: app.service, account: app.auth.me?.id) }
    }
}

private struct StationWatchButton<ButtonLabel: View>: View {
    let following: StationFollowing
    let failed: (String) -> Void
    @ViewBuilder let label: () -> ButtonLabel

    @Environment(AppModel.self) private var app

    var body: some View {
        Button {
            Task { await toggle() }
        } label: {
            label()
        }
        .disabled(following.watch == .unknown || following.watch == .loading)
    }

    private func toggle() async {
        do {
            if following.watch == .failed {
                try await following.retry(service: app.service)
            } else {
                try await following.toggleWatch(service: app.service)
            }
        } catch {
            failed(error.localizedDescription)
        }
    }
}
