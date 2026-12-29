import SwiftUI

struct StationScreen: View {
    let target: StationTarget
    var commentID: Comment.ID?

    @Environment(\.pageStates) private var states
    @State private var holder = PageStateHolder<StationPage>()

    var body: some View {
        StationPageView(page: holder.value(for: route, in: states) { StationPage(target: target, commentID: commentID) })
    }

    private var route: AppRoute {
        guard let commentID, let stationID = target.stationID else { return .station(target) }
        return .comment(id: commentID, stationID: stationID)
    }
}

struct StationPageView: View {
    static let switchDelay: Duration = .milliseconds(200)

    @Bindable var page: StationPage

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isOverMap) private var isOverMap
    @State private var width: CGFloat = 0

    var body: some View {
        ZStack {
            switch page.shown {
            case let .database(id):
                let model = page.database(id, cached: app.records.stations.cachedValue(for: id))
                StationDetailView(model: model, source: sourceBinding)
                    .transition(slide(from: .leading))
            case let .register(id):
                let model = page.register(id, cached: app.records.officialSites.cachedValue(for: id))
                RegisterSiteView(model: model, source: sourceBinding)
                    .transition(slide(from: .trailing))
            case let .estimated(id):
                let model = page.estimated(id, cached: app.mapStore.observed.estimatedSites.point(ofSite: id))
                EstimatedStationView(model: model) { siteID in
                    withAnimation(.snappy) { page.show(.estimated(siteID)) }
                }
                .id(id)
                .transition(.opacity)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .task(id: page.source) { await switchToSource() }
        // A collapsed sheet opens at the top, and startOver runs too late for that
        .onDisappear { if isOverMap, !app.mapStore.isSheetExpanded { page.forgetScroll() } }
    }

    private var sourceBinding: Binding<StationSource>? {
        page.counterpart == nil ? nil : $page.source
    }

    private func switchToSource() async {
        guard page.source != page.shown.source else { return }
        guard let target = page.counterpart else {
            page.source = page.shown.source
            return
        }
        try? await Task.sleep(for: reduceMotion ? .zero : Self.switchDelay)
        guard !Task.isCancelled else { return }
        withAnimation(.snappy) { page.show(target) }
    }

    private func slide(from edge: HorizontalEdge) -> AnyTransition {
        let distance = reduceMotion ? 0 : width / 4
        return .offset(x: edge == .leading ? -distance : distance).combined(with: .opacity)
    }
}
