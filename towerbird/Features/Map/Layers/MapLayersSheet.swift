import SwiftUI

struct MapLayersSheet: View {
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.mapPanelPlace) private var place
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showsSettings = false
    @State private var contentHeight: CGFloat = 0
    @State private var heightBehindSettings: CGFloat?
    @State private var bars = EdgeInsets()

    private static let panel = MapPanelContent.tool(.layers)
    private static let usualHeight: CGFloat = 340
    private static let barsSettle = Duration.milliseconds(100)

    var body: some View {
        let store = app.mapStore
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: metrics.betweenSections) {
                    BasemapPicker()
                    LayersSection()
                }
                .padding(.top, metrics.top)
                .padding(.bottom, bottomPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { bars = $0 }
            .sidePanelPage()
            .containerBackground(.clear, for: .navigation)
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Measure Distance", systemImage: "ruler") {
                        store.startMeasuring()
                        close()
                    }
                    Button("Layer Settings", systemImage: "slider.horizontal.3") { showsSettings = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close", systemImage: "xmark", action: close)
                }
            }
            .navigationDestination(isPresented: $showsSettings) { LayerSettingsView() }
        }
        .environment(\.mapSheetMetrics, metrics)
        .environment(\.hasSolidRows, place != .bottomSheet)
        .raisedPage(showsSettings && place != .bottomSheet)
        .modifier(LayersDetents(
            isOn: place == .bottomSheet,
            height: store.panelFits[Self.panel]?.height ?? Self.usualHeight,
            showsSettings: showsSettings,
            isExpanded: Bindable(store).isPanelExpanded
        ))
        .onChange(of: showsSettings) { _, isShown in
            heightBehindSettings = isShown ? contentHeight : nil
            if !isShown { store.isPanelExpanded = false }
        }
        .onAppear {
            if !showsSettings { store.isPanelExpanded = false }
        }
        .task(id: fit) {
            // A new sheet first reports the bars of the whole screen
            try? await Task.sleep(for: Self.barsSettle)
            if !Task.isCancelled, let fit { store.panelContent(Self.panel, didFit: fit) }
        }
    }

    private var metrics: MapSheetMetrics { verticalSizeClass == .compact ? .tight : .regular }

    // Only an iPhone without a Home button leaves room under the content
    private var bottomPadding: CGFloat {
        place == .bottomSheet ? max(metrics.bottom - bars.bottom, 0) : metrics.bottom
    }

    // A page pushed while its sheet grows stays cut off, so Layer Settings opens at the same height
    private var fit: MapPanelFit? {
        guard contentHeight > 0, bars.top > 0 else { return nil }
        // A sheet adds the room under its content by itself
        let bottom = place.isSidePanel ? bars.bottom : 0
        return MapPanelFit(height: (bars.top + (heightBehindSettings ?? contentHeight) + bottom).rounded(.up), offersMore: showsSettings)
    }
}

private struct LayersDetents: ViewModifier {
    let isOn: Bool
    let height: CGFloat
    let showsSettings: Bool
    @Binding var isExpanded: Bool

    @State private var settled: PresentationDetent?

    private static let settleDelay = Duration.milliseconds(500)

    private var resting: PresentationDetent { .height(height) }
    private var detent: PresentationDetent { showsSettings && isExpanded ? .large : resting }

    // The sheet jumps if the height it's leaving is gone at once
    private var detents: Set<PresentationDetent> {
        let leaving = settled ?? detent
        return showsSettings ? [resting, .large, leaving] : [resting, leaving]
    }

    // Anything taller dims the map, even while the sheet shrinks
    private var backgroundInteraction: PresentationBackgroundInteraction {
        showsSettings || settled == .large ? .enabled(upThrough: resting) : .enabled
    }

    func body(content: Content) -> some View {
        if isOn {
            content
                .presentationDetents(detents, selection: Binding(get: { detent }, set: { isExpanded = $0 == .large }))
                .presentationBackgroundInteraction(backgroundInteraction)
                .presentationContentInteraction(.scrolls)
                .presentationDragIndicator(.visible)
                .task(id: detent) {
                    try? await Task.sleep(for: Self.settleDelay)
                    if !Task.isCancelled { settled = detent }
                }
        } else {
            content
        }
    }
}
