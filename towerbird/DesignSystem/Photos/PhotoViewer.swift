import SwiftUI

private struct StartPhoto: Identifiable {
    let index: Int
    // The same for every photo, or turning to another one would present the viewer again
    let id = 0
}

extension View {
    func photoViewer(index: Binding<Int?>, items: @escaping () -> [PhotoViewer.Item]) -> some View {
        fullScreenCover(item: Binding(get: { index.wrappedValue.map { StartPhoto(index: $0) } }, set: { index.wrappedValue = $0?.index })) { start in
            PhotoViewer(items: items(), startIndex: start.index) { turned in
                if index.wrappedValue != nil { index.wrappedValue = turned }
            }
        }
    }
}

struct PhotoViewer: View {
    struct Item: Identifiable {
        struct StationTag {
            let label: String
            let isStarred: Bool
        }

        let id: String
        let url: URL?
        var fullURL: URL?
        var note: String?
        var author: UserRef?
        var takenAt: Date?
        var uploadedAt: Date?
        var isMain = false
        var stations: [StationTag] = []
        var place: String?
        var width: Int?
        var height: Int?
        var report: ReportSubject?
    }

    enum Context {
        case station(Int)
        case profile
    }

    let items: [Item]
    let didTurn: (Int) -> Void
    @State private var index: Int
    @State private var isChromeVisible = true
    @State private var dragOffset: CGSize = .zero
    @State private var dragMode: DragMode?
    @State private var zoomedPage: Int?
    @State private var infoState = InfoState.hidden
    @State private var isSideInfoOpen = true
    @State private var transition = InfoTransition()
    @State private var infoScroll = ScrollPosition(edge: .top)
    @State private var screenFrame: CGRect = .zero
    @State private var pageFrame: CGRect = .zero
    @State private var heldPageFrame: CGRect?
    @State private var controlsTop: CGFloat = .infinity
    @State private var reportActions = ContentActions()
    @Environment(\.displayScale) private var displayScale
    @Environment(\.imagePipeline) private var pipeline
    @Environment(\.dismiss) private var dismiss

    private enum DragMode {
        case dismiss, info, pass
    }

    private enum InfoState {
        case hidden, inTransit, open
    }

    init(items: [Item], startIndex: Int, didTurn: @escaping (Int) -> Void) {
        self.items = items
        self.didTurn = didTurn
        _index = State(initialValue: startIndex)
    }

    private var current: Item? { items.indices.contains(index) ? items[index] : nil }

    private var isInfoOpen: Bool { infoState == .open }

    private var isInfoLayerShown: Bool { infoState != .hidden }

    var body: some View {
        ZStack {
            TabView(selection: $index) {
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                    ZoomablePhoto(url: item.url, isCurrent: offset == index, onTap: photoTapped) { isZoomed in
                        if isZoomed {
                            zoomedPage = offset
                        } else if zoomedPage == offset {
                            zoomedPage = nil
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        let frame = proxy.frame(in: .global)
                        return CGRect(x: 0, y: frame.minY, width: frame.width, height: frame.height)
                    } action: { frame in
                        if offset == index { pageFrame = frame }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.note ?? String(localized: "Photo \(offset + 1)"))
                    .accessibilityAddTraits(.isImage)
                    .tag(offset)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
            .offset(dragOffset)
            .scaleEffect(1 - dismissProgress * 0.25)
            .simultaneousGesture(pagerDrag)
            .opacity(isInfoLayerShown ? 0 : 1)
            .allowsHitTesting(!isInfoOpen)
            if !isWide, let current {
                // Always there, so opening animates from the pager's photo
                PhotoInfoLayer(
                    item: current,
                    stationLine: stationLine(for: current),
                    aspectRatio: aspectRatio(of: current),
                    page: heldPageFrame ?? pageFrame,
                    controlsTop: controlsTop,
                    transition: transition,
                    scrollPosition: $infoScroll,
                    close: closeInfo,
                    onPhotoDrag: photoDragged,
                    onPhotoDragEnd: photoDragEnded
                )
                .ignoresSafeArea()
                .opacity(isInfoLayerShown ? 1 : 0)
                .allowsHitTesting(isInfoOpen)
                .accessibilityHidden(!isInfoOpen)
            }
            if showsChrome {
                ZStack(alignment: .top) {
                    topShade
                        .allowsHitTesting(false)
                    topBar
                }
                .transition(.opacity)
            }
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                if showsCaption, let current {
                    InfoDriven(transition: transition, value: \.photo, effect: { InfoFade(progress: $0) }) {
                        PhotoCaption(item: current, stationLine: stationLine(for: current))
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(isInfoOpen)
                    .transition(.opacity)
                }
                if showsControls, let current {
                    controls(for: current)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { controlsTop = $0 }
                        .background {
                            if showsCaption {
                                InfoDriven(transition: transition, value: \.photo, effect: { InfoFade(progress: $0) }) {
                                    Color.black.opacity(PhotoCaption.shadeOpacity)
                                }
                                .ignoresSafeArea(edges: .bottom)
                                .allowsHitTesting(false)
                            }
                        }
                        .transition(.opacity)
                }
            }
        }
        .padding(.trailing, showsSideInfo ? Self.sideInfoWidth : 0)
        .overlay(alignment: .trailing) {
            if showsSideInfo, let current {
                sideInfo(for: current)
            }
        }
        .onChange(of: isWide) { resetInfoLayer() }
        .onChange(of: index) { didTurn(index) }
        .background {
            Color.black
                .opacity(1 - dismissProgress)
                .ignoresSafeArea()
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { screenFrame = $0 }
        }
        .contentActions(reportActions)
        .statusBarHidden(!showsChrome)
        .preferredColorScheme(.dark)
        .presentationBackground(.clear)
        .accessibilityAction(.escape, goBack)
        .keyCommand("Close", .cancelAction, action: goBack)
    }

    private func goBack() {
        if isInfoOpen {
            closeInfo()
        } else {
            dismiss()
        }
    }

    private var topBar: some View {
        ZStack {
            if items.count > 1 {
                Text("\(index + 1) of \(items.count)")
                    .font(.headline)
                    .monospacedDigit()
                    .accessibilityAddTraits(.isHeader)
            }
            HStack {
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .controlSize(.large)
                    .buttonBorderShape(.circle)
                    .glassButtonStyle()
                Spacer()
                if let report = current?.report {
                    ReportPhotoButton(subject: report, actions: reportActions)
                        .labelStyle(.iconOnly)
                        .controlSize(.large)
                        .buttonBorderShape(.circle)
                        .glassButtonStyle()
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private var showsChrome: Bool { isChromeVisible && !isInfoOpen && dragMode != .info && dragMode != .dismiss }

    private var showsCaption: Bool { isChromeVisible && dragMode != .dismiss && !showsSideInfo }

    private var isWide: Bool { WindowShape(size: screenFrame.size).layoutBySize == .wide }

    private var showsSideInfo: Bool { isWide && isSideInfoOpen && current != nil }

    private var showsControls: Bool { (isChromeVisible || isInfoLayerShown) && dragMode != .dismiss }

    private var dismissProgress: CGFloat {
        min(max(dragOffset.height / Self.dismissFadeDistance, 0), 1)
    }

    private static let sideInfoWidth: CGFloat = 380
    private static let dismissFadeDistance: CGFloat = 320
    private static let dismissDistance: CGFloat = 120
    private static let dismissFlingDistance: CGFloat = 320
    private static let infoSettleProgress: CGFloat = 0.3
    private static let photoOpening = Animation.smooth(duration: 0.35)
    private static let panelOpening = Animation.smooth(duration: 0.35).delay(0.07)
    private static let photoClosing = Animation.smooth(duration: 0.35)
    private static let panelClosing = Animation.smooth(duration: 0.25)
    private static let barsAnimation = Animation.easeOut(duration: 0.2)
    private static let fallbackAspectRatio: CGFloat = 4 / 3

    private var infoTravel: CGFloat { max(screenFrame.height * (1 - PhotoInfoLayer.photoBottomShare), 1) }

    private var pagerDrag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                if dragMode == nil {
                    let translation = value.translation
                    let mode: DragMode = if zoomedPage == index || abs(translation.height) <= abs(translation.width) {
                        .pass
                    } else if translation.height > 0 {
                        .dismiss
                    } else {
                        isWide ? .pass : .info
                    }
                    if mode == .info { showInfoLayer() }
                    withAnimation(Self.barsAnimation) { dragMode = mode }
                }
                switch dragMode {
                case .dismiss: dragOffset = value.translation
                case .info: transition.track(min(max(-value.translation.height / infoTravel, 0), 1))
                default: break
                }
            }
            .onEnded { value in
                let mode = dragMode
                dragMode = nil
                switch mode {
                case .dismiss:
                    if value.translation.height > Self.dismissDistance || value.predictedEndTranslation.height > Self.dismissFlingDistance {
                        dismiss()
                    } else {
                        withAnimation(.snappy) { dragOffset = .zero }
                    }
                case .info:
                    if transition.photo > Self.infoSettleProgress || -value.predictedEndTranslation.height > infoTravel / 2 {
                        openInfo()
                    } else {
                        closeInfo()
                    }
                default: break
                }
            }
    }

    private var topShade: some View {
        Color.clear
            .frame(height: 24)
            .background {
                LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .top)
            }
            .frame(maxHeight: .infinity, alignment: .top)
    }

    private func controls(for item: Item) -> some View {
        HStack(spacing: isWide ? 12 : nil) {
            if let url = item.url {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
            }
            if !isWide { Spacer() }
            Button("Details", systemImage: isInfoOpen || showsSideInfo ? "info.circle.fill" : "info.circle", action: toggleInfo)
        }
        .labelStyle(.iconOnly)
        .controlSize(.large)
        .buttonBorderShape(.circle)
        .glassButtonStyle()
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func sideInfo(for item: Item) -> some View {
        PhotoInfoPage(
            item: item,
            stationLine: stationLine(for: item),
            bottomInset: 0,
            position: $infoScroll,
            close: {},
            cardColor: Color(uiColor: .tertiarySystemBackground)
        )
        .id(item.id)
        .contentMargins(.top, 52, for: .scrollContent)
        .frame(width: Self.sideInfoWidth)
        .background(Color(uiColor: .secondarySystemBackground))
        .opacity(1 - dismissProgress)
        .transition(.move(edge: .trailing))
    }

    private func photoTapped() {
        withAnimation(.easeInOut(duration: 0.2)) { isChromeVisible.toggle() }
    }

    private func photoDragged(_ translation: CGFloat) {
        transition.track(1 - min(max(translation / infoTravel, 0), 1))
    }

    private func photoDragEnded(_ translation: CGFloat, predicted: CGFloat) {
        if transition.photo < 1 - Self.infoSettleProgress || predicted > infoTravel / 2 {
            closeInfo()
        } else {
            openInfo()
        }
    }

    private func toggleInfo() {
        if isWide {
            withAnimation(Self.photoOpening) { isSideInfoOpen.toggle() }
        } else if isInfoOpen {
            closeInfo()
        } else {
            openInfo()
        }
    }

    private func showInfoLayer() {
        if heldPageFrame == nil { heldPageFrame = pageFrame }
        guard infoState == .hidden else { return }
        withTransaction(\.disablesAnimations, true) { infoState = .inTransit }
    }

    private func openInfo() {
        showInfoLayer()
        withAnimation(Self.barsAnimation) { infoState = .open }
        withAnimation(Self.photoOpening) { transition.photo = 1 }
        withAnimation(Self.panelOpening) { transition.panel = 1 }
    }

    private func closeInfo() {
        guard isInfoLayerShown else { return }
        withAnimation(Self.barsAnimation) { infoState = .inTransit }
        heldPageFrame = nil
        // A spring completes before it visibly settles, so the pager would return early
        withAnimation(Self.panelClosing) { transition.panel = 0 }
        withAnimation(Self.photoClosing, completionCriteria: .removed) {
            transition.photo = 0
        } completion: {
            guard !isInfoOpen else { return }
            withTransaction(\.disablesAnimations, true) {
                infoState = .hidden
                infoScroll.scrollTo(edge: .top)
            }
        }
    }

    private func resetInfoLayer() {
        guard isInfoLayerShown else { return }
        infoState = .hidden
        heldPageFrame = nil
        transition.track(0)
    }

    private func aspectRatio(of item: Item) -> CGFloat {
        if let width = item.width, let height = item.height, width > 0, height > 0 {
            return CGFloat(width) / CGFloat(height)
        }
        if let url = item.url, let image = pipeline.cachedImage(for: .photo(url, maxPixelSize: ZoomablePhoto.pointSize * displayScale)), image.size.height > 0 {
            return image.size.width / image.size.height
        }
        return Self.fallbackAspectRatio
    }

    private func stationLine(for item: Item) -> PhotoStationLine? {
        guard !item.stations.isEmpty else { return nil }
        var text = AttributedString()
        var spoken: [String] = []
        for station in item.stations {
            let label = station.label
            if !text.characters.isEmpty { text += AttributedString(", ") }
            if station.isStarred {
                var star = AttributedString("★ ")
                star.foregroundColor = Color.yellow
                text += star
            }
            text += AttributedString(label)
            spoken.append(station.isStarred ? String(localized: "Main photo for \(label)", comment: "A station this photo is the main photo of, read by VoiceOver") : label)
        }
        var spokenText = spoken.joined(separator: ", ")
        if let place = item.place {
            text += AttributedString(String.gap + place)
            spokenText += ", \(place)"
        }
        return PhotoStationLine(text: text, spokenText: spokenText)
    }
}
