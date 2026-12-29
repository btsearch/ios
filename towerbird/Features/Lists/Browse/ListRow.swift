import SwiftUI

struct ListRow: View {
    let list: UserList

    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                title
                    .font(.body.weight(.semibold))
                    .accessibilityLabel(accessibilityTitle)
                Text("\(list.stationCount) stations")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            // Without this the spacer takes half the room and the name wraps early
            .layoutPriority(1)
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                ForEach((list.operatorCounts ?? []).sorted { $0.count > $1.count }.prefix(4), id: \.operatorId) { entry in
                    OperatorBadge(brand: app.catalog.brand(forOperatorID: entry.operatorId), size: 24)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var title: Text {
        var title = Text(list.name)
        if list.isPublic { title = Text("\(title) \(Self.icon("globe"))") }
        if list.notificationsEnabled == true { title = Text("\(title) \(Self.icon("bell.fill"))") }
        return title
    }

    private var accessibilityTitle: String {
        var parts = [list.name]
        if list.isPublic { parts.append(String(localized: "Public")) }
        if list.notificationsEnabled == true { parts.append(String(localized: "Notifications on")) }
        return .commaJoined(parts)
    }

    private static func icon(_ systemName: String) -> Text {
        Text(Image(systemName: systemName))
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
