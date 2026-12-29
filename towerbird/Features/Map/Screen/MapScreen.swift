import CoreLocation
import SwiftUI

struct MapScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.displayScale) private var displayScale
    @Environment(\.imagePipeline) private var images
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.mapTab) private var mapTab
    @State private var avatar: UIImage?
    @State private var space = MapSpace()
    @State private var compassSlot: CGRect?
    @State private var isKeyboardVisible = false

    private static let trailsStripWidth: CGFloat = 300

    var body: some View {
        let store = app.mapStore
        let layout = app.window.map
        let place = layout.container == .leadingSheet ? MapPanelPlace.leadingSheet(layout.panelRoom(in: space)) : .bottomSheet
        let hasMap = app.mapTab == mapTab
        // Search has its field among the tabs
        let hidesTabs = mapTab == .map && layout.hidesTabs(whenOpen: app.showsMapPanel, isExpanded: store.isPanelFull)
        let hidesControls = isKeyboardVisible && hasMap && mapTab == .search && layout.isPhoneSideways

        ZStack {
            stationMap
                .ignoresSafeArea()
                .task(id: app.auth.me) {
                    guard let me = app.auth.me else {
                        avatar = nil
                        return
                    }
                    avatar = await AvatarImage.image(for: me, diameter: UserBalloon.avatarDiameter, scale: displayScale, pipeline: images)
                }

            if store.measure.isActive {
                crosshair(beside: store.coveredSides)
            }

            overlays(layout, hasMap: hasMap, hidesControls: hidesControls, hidesTabs: hidesTabs)
        }
        .onGeometryChange(for: MapSpace.self) { geometry in
            let safeArea = geometry.safeAreaInsets
            return MapSpace(
                size: CGSize(
                    width: geometry.size.width + safeArea.leading + safeArea.trailing,
                    height: geometry.size.height + safeArea.top + safeArea.bottom
                ),
                safeArea: safeArea
            )
        } action: { space = $0 }
        .onChange(of: hasMap ? layout.arrangement(in: space) : nil, initial: true) { _, arrangement in
            if let arrangement { store.arrange(arrangement) }
        }
        .onChange(of: hasMap) {
            if hasMap, let compassSlot { store.controller.placeCompass(at: compassSlot) }
        }
        .tracksKeyboard($isKeyboardVisible)
        .onChange(of: hidesControls) { store.controller.setCompassHidden(hidesControls) }
        // A turn to portrait removes this screen with the keyboard still up
        .onDisappear { if mapTab == .search { store.controller.setCompassHidden(false) } }
        .toolbarVisibility(hidesTabs ? .hidden : .automatic, for: .tabBar)
        .modifier(MapPanelSheets(place: place))
        .modifier(PanelClosing(store: store))
        .task { await SheetWarmup.run(app: app, settings: settings) }
    }

    private func overlays(_ layout: MapLayout, hasMap: Bool, hidesControls: Bool, hidesTabs: Bool) -> some View {
        let store = app.mapStore
        let measure = store.measure
        let trailsLegend = store.observed.trails.content?.legend
        let sitesOverflow = store.observed.estimatedSitesOverflow
        let coverage = store.observed.coverage.shown
        let sides = store.coveredSides
        let leadingMargin = layout.leadingMargin(besidePanel: sides.left > 0)
        let crosshairOffset = (MapLayout.trailingMargin - leadingMargin - sides.right) / 2
        let isReading = measure.isActive || !measure.saved.isEmpty
        let isBesidePanel = layout.container != .bottomSheet
        let showsStrip = (coverage != nil || trailsLegend != nil) && !(isBesidePanel && store.isLegendInPanel)

        return VStack(spacing: 0) {
            topRow(layout, hasMap: hasMap, hidesControls: hidesControls)
            Spacer(minLength: 0)
            if isReading, layout.countEdge == .top {
                reading
                    .frame(maxWidth: .infinity)
                    .offset(x: crosshairOffset)
                    .padding(.bottom, 10)
            }
            if let sitesOverflow {
                EstimatedSitesOverflowNote(overflow: sitesOverflow)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 8)
                    .transition(.opacity)
            }
            if layout.countEdge == .top {
                credits
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if showsStrip {
                strip
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(layout.countEdge == .top ? .top : .bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            if layout.countEdge == .bottom {
                ReadingRow(crosshairOffset: crosshairOffset) {
                    HStack(spacing: 10) {
                        MapCountLabel(store: store)
                            .layoutPriority(1)
                        credits
                    }
                    if isReading { reading }
                }
            }
        }
        .animation(.snappy, value: trailsLegend != nil)
        .animation(.snappy, value: sitesOverflow)
        .animation(.snappy, value: coverage != nil)
        .animation(.snappy, value: showsStrip)
        .padding(.leading, leadingMargin + sides.left)
        .padding(.trailing, MapLayout.trailingMargin)
        .padding(.top, layout.topMargin)
        .padding(.bottom, layout.bottomMargin(hidesTabs: hidesTabs, beside: sides))
        // Wider content would stretch the map
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
        .animation(.snappy, value: sides)
    }

    private func crosshair(beside sides: UIEdgeInsets) -> some View {
        MeasureCrosshair()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.leading, sides.left)
            .padding(.trailing, sides.right)
            .padding(.bottom, sides.bottom > 0 ? sides.bottom + space.safeArea.bottom : 0)
            .ignoresSafeArea(edges: .vertical)
            .allowsHitTesting(false)
            .transition(.opacity)
    }

    private func topRow(_ layout: MapLayout, hasMap: Bool, hidesControls: Bool) -> some View {
        let store = app.mapStore
        let controlsOffset = layout.controlsOffset(in: space)
        return HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                if layout.countEdge == .top {
                    MapCountLabel(store: store)
                        .fadesOut(hidesControls)
                }
                token
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 10) {
                MapControls(isRow: layout.showsControlsInRow)
                    .fadesOut(hidesControls)
                Color.clear
                    .frame(width: 44, height: 44)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                        compassSlot = frame
                        if hasMap { store.controller.placeCompass(at: frame) }
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .offset(controlsOffset)
            .animation(.snappy, value: controlsOffset)
        }
    }

    @ViewBuilder
    private var token: some View {
        let store = app.mapStore
        if let list = store.list {
            MapListToken(name: list.name) {
                withAnimation(.snappy) { store.exitList() }
            }
            .transition(.blurReplace)
        } else if !store.filters.query.isEmpty {
            MapQueryToken(query: store.filters.query) {
                app.search.apply(store.filters.query)
                app.select(.search)
            } clear: {
                withAnimation(.snappy) { store.filters.query = "" }
            }
            .transition(.blurReplace)
        }
    }

    private var reading: some View {
        MeasureReadout()
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var credits: some View {
        MapCreditsLine(credit: credit, isDark: basemap.isDark)
    }

    @ViewBuilder
    private var strip: some View {
        let store = app.mapStore
        let observed = store.observed
        if let coverage = observed.coverage.shown {
            CoverageStrip(coverage: coverage, isDark: basemap.isDark) {
                store.panel = .coverage
            } retry: {
                observed.coverage.retry()
            } close: {
                observed.coverage.hide()
            }
        } else if let legend = observed.trails.content?.legend {
            TrailsStrip(legend: legend, isDark: basemap.isDark, showsScale: freeWidth >= Self.trailsStripWidth) {
                store.panel = .trails
            } retry: {
                observed.trails.retry()
            }
        }
    }

    private var freeWidth: CGFloat {
        let sides = app.mapStore.coveredSides
        return space.size.width - space.safeArea.leading - space.safeArea.trailing - sides.left - 2 * MapLayout.trailingMargin
    }

    private var stationMap: StationMapView {
        StationMapView(store: app.mapStore, basemap: basemap, userAvatar: avatar, showsUserLocation: app.location.isGranted)
    }

    private var basemap: MapBasemap {
        settings.basemap(in: colorScheme)
    }

    private var credit: MapCredit {
        let credit = basemap.credit
        return app.mapStore.observed.drawsMeasurements ? credit.prepending(MapCredits.measurements) : credit
    }
}

private struct PanelClosing: ViewModifier {
    let store: MapStore

    func body(content: Content) -> some View {
        content
            .onChange(of: store.observed.coverage.shown == nil) { _, isOff in
                if isOff, store.panel == .coverage { store.panel = nil }
            }
            .onChange(of: store.observed.trails.content == nil) { _, isOff in
                if isOff, store.panel == .trails { store.panel = nil }
            }
    }
}

private extension View {
    func fadesOut(_ isHidden: Bool) -> some View {
        opacity(isHidden ? 0 : 1)
            .allowsHitTesting(!isHidden)
            .accessibilityHidden(isHidden)
            .animation(.easeInOut(duration: 0.2), value: isHidden)
    }
}
