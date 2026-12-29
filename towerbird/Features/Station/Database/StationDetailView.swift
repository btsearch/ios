import SwiftUI

struct StationDetailView: View {
    @Bindable var model: StationDetailModel
    let source: Binding<StationSource>?

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasShownTabs = false

    private static let layoutTime: Duration = .milliseconds(100)

    var body: some View {
        StationPanel(model: model, source: source) { station in
            content(station)
        }
    }

    private func content(_ station: Station) -> some View {
        let catalog = app.catalog
        let subject = StationSubject(station: station, catalog: catalog)
        let identity = StationIdentity(station, catalog: catalog)

        return ScrollViewReader { proxy in
            StationPanelPage(
                hero: station.location.map { StationHeroMap(coordinate: $0.coordinate, directions: Azimuth.directions(of: station.sectors), brand: catalog.brand(forOperatorID: station.operatorId), ring: .standard) },
                title: subject.title,
                identity: identity,
                shareURL: app.server.stationPage(station.id),
                scroll: model.scroll,
                reload: { await model.reload(using: app) }
            ) {
                if app.offers(.submissions), catalog.capabilities(of: station).acceptsSubmissions {
                    SignInGate(reason: "Sign in to suggest changes to this station.") {
                        model.editor = editor(for: station)
                    } label: {
                        Label("Edit Station", systemImage: "pencil")
                    }
                }
            } header: {
                StationIdentityHeader(
                    identity: identity,
                    virtualBadge: VirtualStationBadge(station, among: model.neighbours, catalog: catalog) { app.push(.station(.database($0))) },
                    source: source,
                    registerName: model.registerName(catalog: catalog)
                )
            } content: { metrics in
                StationBody(model: model, station: station, metrics: metrics, proxy: proxy) { model.openedCell = $0 }
            }
            .contentActions(model.contentActions)
            .onChange(of: app.moderation.revision) { _, revision in
                guard model.comments != nil else { return }
                Task { await model.loadComments(service: app.service, revision: revision) }
            }
            .task {
                guard model.mentionedComment != nil, !hasShownTabs else { return }
                hasShownTabs = true
                // The comments load once their tab is on screen
                try? await Task.sleep(for: Self.layoutTime)
                proxy.scrollTo(StationTabsAnchor.tabs, anchor: .top)
            }
            .onChange(of: model.commentToReveal, initial: true) { _, comment in
                if let comment { Task { await reveal(comment, in: proxy) } }
            }
            .opensMeasuredCell($model.openedCell) { .database(model.station.value ?? station, $0) }
            .editorSheet(item: $model.editor) { editor, showSubmissions in
                EditStationView(session: editor, onShowSubmissions: showSubmissions)
            }
        }
    }

    private func reveal(_ comment: Comment.ID, in proxy: ScrollViewProxy) async {
        async let highlight: Void = model.highlightMention()
        // The rows have no position until the next layout
        try? await Task.sleep(for: Self.layoutTime)
        withAnimation(reduceMotion ? nil : .snappy) { proxy.scrollTo(comment, anchor: .center) }
        await highlight
    }

    private func editor(for station: Station) -> EditorSession {
        EditorSession(station: station, catalog: app.catalog) { [weak model] in
            Task { await model?.reload(using: app) }
        }
    }
}
