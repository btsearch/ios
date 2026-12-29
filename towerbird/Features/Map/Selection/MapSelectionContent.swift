import SwiftUI

struct MapSelectionContent: View {
    let presented: PresentedSelection?
    let fitHeight: (CGFloat) -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.isBesideMap) private var isBesideMap

    var body: some View {
        let store = app.mapStore
        let selection = presented?.selection
        let isLarge = store.isSheetExpanded
        Group {
            switch selection {
            case let .location(id):
                if let focus = presented?.focus, let page = presented?.page {
                    StationSheet(
                        focus: focus,
                        pin: pin,
                        page: page,
                        isExpanded: isLarge,
                        fitHeight: { fit($0, station: focus.stationID) },
                        expand: expand,
                        back: back(from: focus),
                        close: close
                    )
                    .id(focus.stationID)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    LocationSheet(locationID: id, pin: pin, listedStationIDs: listed?.stations, fitHeight: { fit($0, station: nil) }, close: close, openStation: { store.openStation($0, at: id, from: .locationSheet) })
                        .scrollDisabled(!isLarge)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
            case let .register(id):
                openingPages {
                    RegisterLocationSheet(locationID: id, pin: pin, listedSiteIDs: listed?.sites, fitHeight: { fit($0, station: nil) }, close: close, openSite: { app.push(.station(.register($0))) })
                }
                .scrollDisabled(!isLarge)
            case let .links(ids):
                MicrowaveLinksSheet(ids: ids, close: close)
                    .scrollDisabled(!isLarge)
            case let .plannedEMF(id):
                PlannedEMFSheet(spotID: id, fitHeight: { fit($0, station: nil) }, close: close)
                    .scrollDisabled(!isLarge)
            case let .estimatedSite(id):
                if let page = presented?.page {
                    GrowingStationSheet(page: page, isExpanded: isLarge, fitHeight: { fit($0, station: nil) }, close: close) { fitCard in
                        EstimatedSiteSheet(siteID: id, fitHeight: fitCard, close: close, open: { open($0, on: page) })
                            .scrollDisabled(true)
                    }
                } else {
                    openingPages(pushesInSheet: true) {
                        EstimatedSiteSheet(siteID: id, fitHeight: { fit($0, station: nil) }, close: close, open: { app.push(.station($0)) })
                    }
                    .scrollDisabled(!isLarge)
                }
            case .userLocation:
                UserLocationSheet(fitHeight: { fit($0, station: nil) }, close: close)
                    .scrollDisabled(!isLarge)
            case nil:
                Color.clear
            }
        }
        .animation(.snappy(duration: 0.3), value: presented?.focus?.stationID)
        .id(selection)
    }

    @ViewBuilder
    private func openingPages<Root: View>(pushesInSheet: Bool = false, @ViewBuilder _ root: () -> Root) -> some View {
        let pages = app.mapStore.sheetPages
        if pushesInSheet || isBesideMap || !pages.path.isEmpty {
            let root = root()
            PageStackView(pages: pages) {
                root
                    .toolbarVisibility(.hidden, for: .navigationBar)
                    .containerBackground(.clear, for: .navigation)
            }
            .environment(\.isOverMap, true)
        } else {
            root()
        }
    }

    private var pin: MapPin? {
        app.mapStore.pin(for: presented?.selection)
    }

    private var listed: ListItemIDs? {
        app.mapStore.list.flatMap { app.lists.itemIDs[$0.id] }
    }

    private func close() {
        app.mapStore.select(nil)
    }

    private func expand() {
        withAnimation(.snappy) { app.mapStore.isSheetExpanded = true }
    }

    private func open(_ target: StationTarget, on page: StationPage) {
        if target == page.target {
            expand()
        } else {
            app.push(.station(target))
        }
    }

    private func back(from focus: StationFocus) -> (() -> Void)? {
        if focus.offersBack { return { app.mapStore.closeStation() } }
        return focus.origin == .search && app.showsSearchOverMap ? close : nil
    }

    // Content sliding out still reports its height
    private func fit(_ height: CGFloat, station stationID: Int?) {
        guard app.mapStore.stationFocus?.stationID == stationID else { return }
        fitHeight(height)
    }
}
