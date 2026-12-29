import SwiftUI

struct HistoryEntryRow: View {
    static let iconSize: CGFloat = 34
    static let textInset: CGFloat = 16 + iconSize + 12

    let entry: HistoryEntry

    @Environment(AppModel.self) private var app

    var body: some View {
        let fields = entry.changes.flatMap { $0.fields ?? [] }.compactMap { FieldDiff(field: $0, catalog: app.catalog) }
        let cells = entry.changes.flatMap { change in (change.cells ?? []).map { HistoryCellEntry(action: change.action, cell: $0) } }
        HStack(alignment: .top, spacing: 12) {
            HistoryKindIcon(entry: entry)
                .frame(width: Self.iconSize, height: Self.iconSize)
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.isRevert ? String(localized: "Changes reverted") : entry.changes[0].title)
                        .font(.body.weight(.semibold))
                    if let revertStatus {
                        Label(revertStatus, systemImage: "arrow.uturn.backward")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(Array(fields.enumerated()), id: \.offset) { _, field in
                    FieldDiffView(diff: field)
                }
                if !cells.isEmpty {
                    HistoryCellChanges(cells: cells)
                }
                if HistoryPhotos.hasPhotos(in: entry.changes) {
                    HistoryPhotos(changes: entry.changes)
                }
                meta
            }
        }
        .padding(.vertical, 8)
    }

    private var revertStatus: String? {
        let statuses = Set(entry.changes.compactMap(\.revertStatus))
        if statuses.contains(.complete) { return String(localized: "Reverted", comment: "Badge on a change that was later undone") }
        if statuses.contains(.partial) { return String(localized: "Partially reverted", comment: "Badge on a change that was later partly undone") }
        return nil
    }

    @ViewBuilder
    private var meta: some View {
        if let username = entry.item.author?.username {
            NavigationLink(route: .user(username: username)) { metaLabel }
                .buttonStyle(.plain)
        } else {
            metaLabel
        }
    }

    private var metaLabel: some View {
        let item = entry.item
        let time = item.createdAt.formatted(date: .omitted, time: .shortened)
        return HStack(spacing: 6) {
            if let author = item.author {
                AvatarView(url: author.avatarURL, name: author.displayName, size: 20)
            } else {
                Image(systemName: sourceSymbol)
                    .font(.caption)
                    .accessibilityHidden(true)
            }
            GapText(String.gapJoined(time, byline))
                .lineLimit(1)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }

    private var byline: String? {
        if let author = entry.item.author {
            guard let username = author.username else { return author.displayName }
            guard let name = author.name else { return "@\(username)" }
            return "\(name) (@\(username))"
        }
        switch entry.item.source {
        case .imported?: return String(localized: "Import")
        case .system?: return String(localized: "System")
        case .api?, .other?, nil: return nil
        }
    }

    private var sourceSymbol: String {
        switch entry.item.source {
        case .imported?: "square.and.arrow.up"
        case .system?: "gearshape"
        case .api?, .other?, nil: "square.and.pencil"
        }
    }
}

private struct HistoryKindIcon: View {
    let entry: HistoryEntry

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(0.15), in: .circle)
            .accessibilityHidden(true)
    }

    private var symbol: String {
        if entry.isRevert { return "arrow.uturn.backward" }
        switch entry.kind {
        case .station: return "antenna.radiowaves.left.and.right"
        case .location: return "mappin.and.ellipse"
        case .cells: return "cellularbars"
        case .sectors: return "safari"
        case .identifiers: return "person.text.rectangle"
        case .backhaul: return "cable.connector"
        case .photos: return "camera"
        case .other: return "info.circle"
        }
    }

    private var tint: Color {
        if entry.isRevert { return .gray }
        return entry.action.tint
    }
}

extension HistoryChange.Action {
    var tint: Color {
        switch self {
        case .create: .green
        case .delete: .red
        case .update, .other: .accentColor
        }
    }
}

extension FieldDiff {
    @MainActor
    init?(field: FieldChange, catalog: Catalog) {
        let from = FieldText.value(field.field, field.from, catalog: catalog)
        let to = FieldText.value(field.field, field.to, catalog: catalog)
        guard from != nil || to != nil else { return nil }
        self.init(label: FieldText.label(for: field.field), from: from, to: to)
    }
}
