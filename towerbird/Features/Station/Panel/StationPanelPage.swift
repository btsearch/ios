import SwiftUI

struct StationPanelMetrics {
    let barHeight: CGFloat
    let visibleHeight: CGFloat
    let isWide: Bool
}

struct StationPanelPage<Header: View, Content: View, Actions: View>: View {
    let hero: StationHeroMap?
    let title: String
    let identity: StationIdentity
    let shareURL: URL?
    let scroll: StationScroll
    let reload: () async -> Void
    @ViewBuilder let actions: () -> Actions
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: (StationPanelMetrics) -> Content

    @Environment(\.isBesideMap) private var isBesideMap
    @State private var showsTitle = false
    @State private var isPastHero = false
    @State private var barHeight: CGFloat = 0
    @State private var visibleHeight: CGFloat = 0
    @State private var isWide = false

    private static var widePage: CGFloat { 760 }

    var body: some View {
        let hero = isBesideMap ? nil : hero
        let hasHero = hero != nil
        let headerTop = hasHero ? StationHeroMap.height - barHeight - PanelLayout.headerOverlap : PanelLayout.plainHeaderTop
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                if let hero {
                    hero
                        .frame(height: StationHeroMap.height)
                        .overlay(alignment: .bottom) {
                            LinearGradient(colors: [.clear, Color(uiColor: .systemGroupedBackground)], startPoint: .top, endPoint: .bottom)
                                .frame(height: PanelLayout.heroFadeHeight)
                                .allowsHitTesting(false)
                        }
                        .padding(.top, -barHeight)
                }

                header()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .contain)
                    .padding(.horizontal, 20)
                    .overlayPreferenceValue(LogoTopKey.self) { logoTop in
                        if hasHero, let logoTop { MapCreditsAboveLogo(logoTop: logoTop) }
                    }
                    .padding(.top, hasHero ? -PanelLayout.headerOverlap : PanelLayout.plainHeaderTop)
                    .padding(.bottom, 18)

                content(StationPanelMetrics(barHeight: barHeight, visibleHeight: visibleHeight, isWide: isWide))
            }
            .steadyTextColors()
        }
        .keepsScroll(in: scroll, headerTop: headerTop)
        .softTopScrollEdge(hidden: hasHero && !isPastHero)
        .onScrollGeometryChange(for: PanelScrollStage.self) { geometry in
            PanelScrollStage(offset: geometry.contentOffset.y + geometry.contentInsets.top, hasHero: hasHero)
        } action: { _, stage in
            withAnimation(.easeInOut(duration: 0.2)) {
                isPastHero = stage.isPastHero
                showsTitle = stage.showsTitle
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { visibleHeight = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { barHeight = $0 }
        .onGeometryChange(for: Bool.self) { $0.size.width >= Self.widePage } action: { isWide = $0 }
        .refreshable { await reload() }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                StationBarTitle(identity: identity)
                    .opacity(showsTitle ? 1 : 0)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                if let shareURL {
                    ShareLink(item: shareURL, subject: Text(title)) {
                        Label("Share station", systemImage: "square.and.arrow.up")
                    }
                }
                actions()
            }
        }
    }
}

private struct MapCreditsAboveLogo: View {
    let logoTop: Anchor<CGPoint>

    var body: some View {
        GeometryReader { header in
            Color.clear
                .allowsHitTesting(false)
                .overlay(alignment: .topLeading) {
                    StillMapCredits(isFaded: true)
                        .padding(.leading, 8)
                        .alignmentGuide(.top) { $0[.bottom] - header[logoTop].y }
                }
        }
    }
}

private struct StationBarTitle: View {
    let identity: StationIdentity

    var body: some View {
        VStack(spacing: 0) {
            if let displayID = identity.displayID {
                HStack(spacing: 4) {
                    Text(verbatim: displayID)
                        .font(.headline)
                    if identity.isConfirmed {
                        ConfirmedSeal()
                            .font(.footnote)
                    }
                }
            }
            HStack(spacing: 6) {
                Text(verbatim: identity.operatorName)
                    .layoutPriority(1)
                if let place = identity.note?.text ?? identity.address ?? identity.city {
                    Text(verbatim: place)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private enum PanelLayout {
    static let heroFadeHeight: CGFloat = 120
    static let headerOverlap: CGFloat = 46
    static let plainHeaderTop: CGFloat = 16
}

private struct PanelScrollStage: Equatable {
    private static let pastHeroOffset: CGFloat = 120
    private static let titleOffsetWithHero: CGFloat = 300
    private static let titleOffsetWithoutHero: CGFloat = 80

    let isPastHero: Bool
    let showsTitle: Bool

    init(offset: CGFloat, hasHero: Bool) {
        isPastHero = offset > Self.pastHeroOffset
        showsTitle = offset > (hasHero ? Self.titleOffsetWithHero : Self.titleOffsetWithoutHero)
    }
}
