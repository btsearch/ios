import SwiftUI

struct StationBody: View {
    @Bindable var model: StationDetailModel
    let station: Station
    let metrics: StationPanelMetrics
    let proxy: ScrollViewProxy
    let openCell: (Cell) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        // Station's == ignores what a seed lacks, so the input can still be the seed
        let station = model.station.value ?? self.station
        let brand = app.catalog.brand(forOperatorID: station.operatorId)
        let subject = StationSubject(station: station, catalog: app.catalog)
        let capabilities = app.catalog.capabilities(of: station)
        let tabs = availableTabs(station)
        let stations = stationsAtLocation(station)

        VStack(spacing: 0) {
            notices(station)

            if stations.count >= 2 {
                NeighbourChips(stations: stations, currentID: station.id)
                    .padding(.bottom, 18)
            }

            StationActionTiles(
                following: model.following,
                history: StationHistoryRoute(stationID: station.id, subject: subject),
                terrain: capabilities.supportsTerrain ? TerrainRoute(target: subject.target, coordinate: station.location?.coordinate, receiverBounds: capabilities.receiverBounds) : nil,
                watchFailed: { model.actionError = $0 }
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }

        StationTabsSection(tabs: tabs, selection: $model.tab, title: \.title, metrics: metrics, proxy: proxy) { tab in
            if tab == .comments { await model.loadComments(service: app.service, revision: app.moderation.revision) }
        } content: {
            VStack(spacing: 22) {
                switch model.tab {
                case .details:
                    StationDetailsTab(station: station, emfReports: model.emfReports, subject: subject, isWide: metrics.isWide, collapsedGroups: $model.collapsedGroups, openCell: openCell)
                case .azimuths:
                    StationAzimuthsTab(station: station, brand: brand)
                case .comments:
                    StationCommentsTab(
                        comments: model.comments,
                        retry: { Task { await model.loadComments(service: app.service, revision: app.moderation.revision) } },
                        post: { await model.postComment(service: app.service) },
                        draft: model.commentDraft,
                        actions: model.contentActions,
                        highlighted: model.highlightedComment,
                        openedPhoto: $model.openedCommentPhoto
                    )
                case .photos:
                    StationPhotosTab(photos: model.photos, stationID: model.stationID, openedPhoto: $model.openedPhoto) {
                        Task { await model.loadPhotos(service: app.service, refresh: false) }
                    }
                }
            }
            .id(model.isSeeded)
        }
    }

    private func availableTabs(_ station: Station) -> [StationTab] {
        StationTab.allCases.filter { tab in
            switch tab {
            case .azimuths: !(station.sectors ?? []).isEmpty
            case .comments: app.offers(.comments)
            default: true
            }
        }
    }

    private func stationsAtLocation(_ station: Station) -> [Station] {
        let others = app.catalog.sortedByBrand(model.neighbours.filter { $0.id != station.id })
        return others.isEmpty ? [] : others + [station]
    }

    @ViewBuilder
    private func notices(_ station: Station) -> some View {
        let notes = station.notes?.nonBlankValue
        if notes != nil || station.status == .inactive {
            VStack(spacing: 10) {
                if let notes {
                    NoticeCard(title: Text("Internal notes"), message: Text(notes), systemImage: "note.text", tint: .accentColor, collapsedLines: 4)
                        .textSelection(.enabled)
                }
                if station.status == .inactive {
                    NoticeCard(
                        title: Text("Station marked for removal"),
                        message: Text("This station isn't active anymore and will be removed from the database."),
                        systemImage: "exclamationmark.triangle.fill",
                        tint: .red
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 18)
        }
    }
}
