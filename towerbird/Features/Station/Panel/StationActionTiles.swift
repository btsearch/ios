import SwiftUI

struct StationActionTiles: View {
    @Bindable var following: StationFollowing
    var history: StationHistoryRoute?
    let terrain: TerrainRoute?
    let watchFailed: (String) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        if history != nil || app.auth.isSignedIn || terrain != nil {
            HStack(spacing: 8) {
                if let history {
                    NavigationLink(route: .history(history)) {
                        ActionTileLabel(title: "History", systemImage: "clock.arrow.circlepath")
                    }
                }
                StationAccountButtons(following: following, isAddingToList: $following.isAddingToList, failed: watchFailed) { action in
                    ActionTileLabel(title: action.title, systemImage: action.systemImage)
                }
                if let terrain {
                    NavigationLink(route: .terrain(terrain)) {
                        ActionTileLabel(title: "Terrain", systemImage: "mountain.2")
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

struct ActionTileLabel: View {
    let title: LocalizedStringKey
    let systemImage: String

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(height: 24)
                .contentTransition(.symbolEffect(.replace))
            Text(title)
                .font(.caption.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.tint)
        .frame(maxWidth: .infinity, minHeight: 62)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
    }
}
