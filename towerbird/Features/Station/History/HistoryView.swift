import SwiftUI

struct StationHistoryRoute: Hashable {
    let stationID: Int
    let subject: StationSubject
}

struct HistoryView: View {
    let route: StationHistoryRoute

    @Environment(AppModel.self) private var app
    @State private var pager = CursorPager<HistoryItem>()
    @State private var filter: HistoryCategory?

    // `List` rows jump when cells expand
    var body: some View {
        let items = pager.items ?? []
        let days = HistoryDay.group(items, filter: filter)
        let categories = HistoryCategory.present(in: items)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 14) {
                    heading
                    if categories.count > 1 { chips(categories) }
                }

                ForEach(days, id: \.day) { group in
                    CardSection(Self.title(forDay: group.day)) {
                        ForEach(group.entries) { entry in
                            HistoryEntryRow(entry: entry)
                        }
                    }
                    .environment(\.cardDividerInset, HistoryEntryRow.textInset)
                }

                switch pager.state {
                case .loading:
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                case .failed:
                    EmptyView()
                case .loaded:
                    PagingFooter(pager, failure: "Couldn't load more history.") {
                        if !days.isEmpty {
                            Text("Start of recorded history")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .overlay {
            if case let .failed(message) = pager.state {
                ContentUnavailableView {
                    Label("Couldn't Load Change History", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") { Task { await load() } }
                }
            } else if pager.items != nil, pager.cursor == nil, days.isEmpty {
                ContentUnavailableView(
                    "No Changes Recorded",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Changes made before change tracking was introduced may not be listed here.")
                )
            }
        }
        .task {
            if pager.items == nil { await load() }
        }
        .refreshable { await load() }
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.large)
    }

    private func load() async {
        let stationID = route.stationID
        let service = app.service
        await pager.load { try await service.history(stationID: stationID, cursor: $0) }
    }

    private var heading: some View {
        HStack(spacing: 6) {
            StationSubjectLine(subject: route.subject, badgeSize: 16)
        }
        .lineLimit(1)
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
    }

    private func chips(_ categories: [HistoryCategory]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                FilterChip("All", isOn: filter == nil) { select(nil) }
                ForEach(categories, id: \.self) { category in
                    FilterChip(category.title, isOn: filter == category) { select(category) }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }

    private func select(_ category: HistoryCategory?) {
        withAnimation(.snappy) { filter = category }
    }

    private static func title(forDay day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "Today") }
        if calendar.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return Formatting.shortDate(day)
    }
}
