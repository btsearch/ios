import MapKit
import SwiftUI

struct NotificationsView: View {
    @Environment(AppModel.self) private var app
    @State private var list = CursorPager<AppNotification>()
    @State private var toast: String?
    @State private var isConfirmingClear = false

    private var store: NotificationsStore { app.notifications }

    private var hasUnread: Bool { list.items?.contains { !$0.isRead } == true }

    var body: some View {
        List {
            ForEach(list.items ?? []) { item in
                NotificationRow(item: item) { markRead(item) }
                    .onTapGesture { Task { await open(item) } }
                    .accessibilityAddTraits(.isButton)
                    .swipeActions(edge: .leading) {
                        if !item.isRead {
                            Button("Mark as Read", systemImage: "envelope.open") { markRead(item) }
                                .tint(.accentColor)
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Delete", systemImage: "trash", role: .destructive) { Task { toast = await store.delete(item, from: list) } }
                    }
            }

            PagingFooter(list, failure: "Couldn't load older notifications.") {
                if list.hasLoadedMore {
                    Text("That's all your notifications")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            switch list.state {
            case let .failed(message):
                LoadFailureView(title: "Couldn't Load Notifications", systemImage: "bell.slash", message: message) { Task { await store.load(into: list) } }
            case .loading:
                ProgressView()
            case let .loaded(items) where items.isEmpty:
                ContentUnavailableView(
                    "No Notifications Yet",
                    systemImage: "bell",
                    description: Text("Decisions on your submissions and changes to stations you watch will show up here.")
                )
            case .loaded:
                EmptyView()
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if hasUnread {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Mark All as Read", systemImage: "checkmark.circle") { Task { toast = await store.markAllRead(in: list) } }
                }
            }
            if list.items?.isEmpty == false {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("More", systemImage: "ellipsis") {
                        Button("Clear All", systemImage: "trash", role: .destructive) { isConfirmingClear = true }
                    }
                    .confirmationDialog("Clear All Notifications?", isPresented: $isConfirmingClear, titleVisibility: .visible) {
                        Button("Clear All", role: .destructive) { Task { toast = await store.clearAll(in: list) } }
                    } message: {
                        Text("This deletes all your notifications, including unread ones. You can't undo this.")
                    }
                }
            }
        }
        .refreshable { await store.load(into: list) }
        .toast($toast)
        .task {
            if list.items == nil { await store.load(into: list) }
        }
    }

    private func markRead(_ item: AppNotification) {
        Task { toast = await store.markRead(item, in: list) }
    }

    private func open(_ item: AppNotification) async {
        if app.offers(.submissions), let route = item.ownSubmissionRoute {
            app.push(.you(route))
        } else if let id = item.station?.id, let commentID = item.commentId {
            app.push(.comment(id: commentID, stationID: id))
        } else if let id = item.station?.id {
            app.push(.station(.database(id)))
        } else if let id = item.officialSite?.id {
            app.push(.station(.register(id)))
        } else if let coordinate = item.officialSite?.location?.coordinate {
            app.showOnMap(.place(coordinate, framing: .place, marksPoint: true))
        }
        toast = await store.markRead(item, in: list)
    }
}

private extension AppNotification {
    var ownSubmissionRoute: YouRoute? {
        switch type {
        case .submissionAccepted, .submissionRejected:
            return submission.map { YouRoute.submission(id: $0.id) } ?? YouRoute.submissions
        // The server deletes a submission whose photos never arrived
        case .submissionPhotoUploadFailed:
            return .submissions
        default:
            return nil
        }
    }
}

struct NotificationRow: View {
    let item: AppNotification
    let onRead: () -> Void

    var body: some View {
        let content = NotificationContent(item)
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(item.isRead ? Color.clear : Color.accentColor)
                .frame(width: 8, height: 8)
                .padding(.top, 13)
                .accessibilityHidden(true)

            Image(systemName: content.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(content.color)
                .frame(width: 32, height: 32)
                .background(content.color.opacity(0.14), in: .rect(cornerRadius: 9, style: .continuous))
                .opacity(item.isRead ? 0.7 : 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(content.title)
                        .font(.subheadline.weight(item.isRead ? .regular : .semibold))
                        .foregroundStyle(item.isRead ? Color.secondary : Color.primary)
                    Spacer(minLength: 4)
                    Text(Formatting.shortRelative(item.updatedAt ?? item.createdAt))
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .fixedSize()
                }

                if site != nil || !content.facts.isEmpty {
                    siteLine(facts: content.facts)
                }

                if let note = item.reviewNote, !note.isEmpty {
                    ExpandableText(Text(note).font(.subheadline).foregroundStyle(Color.primary), collapsedLines: 2, onExpand: onRead)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 10, style: .continuous))
                }

                if let person = content.person {
                    Text(person)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        // A label would replace the combined row, so the unread state is its value
        .accessibilityValue(item.isRead ? Text(verbatim: "") : Text("Unread"))
    }

    private var site: AppNotification.Site? { item.station ?? item.officialSite }

    private func siteLine(facts: [String]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let site {
                OperatorSiteLabel(operatorID: site.operatorId, siteID: site.siteId ?? "")
            }
            if !facts.isEmpty {
                GapText(String.gapJoined(facts))
                    .lineLimit(2)
            }
        }
        .font(.footnote)
        .foregroundStyle(Color.secondary)
    }
}

private struct NotificationContent {
    let title: String
    let symbol: String
    let color: Color
    let facts: [String]
    let person: String?

    init(_ item: AppNotification) {
        switch item.type {
        case .submissionAccepted:
            self.init(title: String(localized: "Submission approved"), symbol: "checkmark", color: Color.green, person: Self.reviewer(of: item))
        case .submissionRejected:
            self.init(title: String(localized: "Submission rejected"), symbol: "xmark", color: Color.red, person: Self.reviewer(of: item))
        case .submissionPhotoUploadFailed:
            self.init(title: String(localized: "Submission deleted because its photos didn't upload"), symbol: "photo.badge.exclamationmark", color: Color.red)
        case .submissionCreated:
            self.init(
                title: String(localized: "New submission"),
                symbol: "plus",
                color: Color.accentColor,
                facts: Self.submissionFacts(item),
                person: Self.credit(item.submitter)
            )
        case .stationCellsChanged:
            self.init(title: String(localized: "Station cells changed"), symbol: "cellularbars", color: Color.cyan, facts: Self.cellFacts(item))
        case .stationPhotosAdded:
            self.init(title: String(localized: "Station photos added"), symbol: "photo", color: Color.purple, facts: Self.eventFacts(item))
        case .stationCommentApproved:
            self.init(title: String(localized: "New station comment"), symbol: "text.bubble", color: Color.orange, facts: Self.eventFacts(item))
        case .commentMention:
            self.init(title: String(localized: "You were mentioned in a comment"), symbol: "at", color: Color.accentColor, person: Self.credit(item.author))
        case .officialPermitsChanged:
            self.init(title: String(localized: "Station permits changed"), symbol: "doc.text", color: Color.orange, facts: Self.permitFacts(item))
        case .other:
            self.init(title: String(localized: "Update", comment: "Noun: a change to a station"), symbol: "bell", color: Color.secondary)
        }
    }

    private init(title: String, symbol: String, color: Color, facts: [String] = [], person: String? = nil) {
        self.title = title
        self.symbol = symbol
        self.color = color
        self.facts = facts
        self.person = person
    }

    private static func credit(_ user: UserRef?) -> String? {
        user.map { String(localized: "By \($0.displayName)", comment: "Credit before a person's name: who took a photo or sent a submission") }
    }

    private static func reviewer(of item: AppNotification) -> String? {
        item.reviewer.map { String(localized: "Reviewed by \($0.displayName)") }
    }

    private static func submissionFacts(_ item: AppNotification) -> [String] {
        guard let action = item.submission?.action, action != .other else { return [] }
        return [action.title]
    }

    private static func eventFacts(_ item: AppNotification) -> [String] {
        guard let events = item.count, events > 1 else { return [] }
        return [String(localized: "\(events) events")]
    }

    private static func cellFacts(_ item: AppNotification) -> [String] {
        guard let cells = item.cells else { return [] }
        var facts: [String] = []
        if cells.added > 0 { facts.append(String(localized: "\(cells.added) added", comment: "Number of cells added to a station")) }
        if cells.removed > 0 { facts.append(String(localized: "\(cells.removed) removed", comment: "Number of cells removed from a station")) }
        if cells.updated > 0 { facts.append(String(localized: "\(cells.updated) updated", comment: "Number of a station's cells that changed")) }
        return facts
    }

    private static func permitFacts(_ item: AppNotification) -> [String] {
        let added = item.permits?.added ?? 0, removed = item.permits?.removed ?? 0
        var facts: [String] = []
        if added > 0 { facts.append(String(localized: "\(added) new permits")) }
        if removed > 0 { facts.append(String(localized: "\(removed) permits removed")) }
        if let sites = item.officialSitesAdded, sites > 0 { facts.append(String(localized: "\(sites) new register stations")) }
        if item.isRemovedFromRegister == true { facts.append(String(localized: "Station removed from the register")) }
        return facts
    }
}
