import SwiftUI

struct StationSubject: Hashable {
    let target: StationTarget
    let operatorID: Int?
    let title: String
}

extension StationSubject {
    @MainActor
    init(station: Station, catalog: Catalog) {
        self.init(target: .database(station.id), operatorID: station.operatorId, title: catalog.title(for: station))
    }

    @MainActor
    init(site: OfficialSite, catalog: Catalog) {
        self.init(target: .register(site.id), operatorID: site.operatorId, title: catalog.title(for: site))
    }
}

struct StationSubjectLine: View {
    let subject: StationSubject
    let badgeSize: CGFloat

    @Environment(AppModel.self) private var app

    var body: some View {
        OperatorBadge(brand: app.catalog.brand(forOperatorID: subject.operatorID), size: badgeSize)
        Text(verbatim: subject.title)
    }
}

extension View {
    func stationSubpageTitle(_ title: LocalizedStringKey, subject: StationSubject) -> some View {
        modifier(StationSubpageTitle(title: title, subject: subject))
    }
}

private struct StationSubpageTitle: ViewModifier {
    let title: LocalizedStringKey
    let subject: StationSubject

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 1) {
                        Text(title)
                            .font(.headline)
                        HStack(spacing: 4) {
                            StationSubjectLine(subject: subject, badgeSize: 14)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                }
            }
    }
}
