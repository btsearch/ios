import SwiftUI

struct FittedSheet<Header: View, Content: View>: View {
    var contentID: Int?
    var keepsBackgroundInteractive = false
    @Binding var isExpanded: Bool
    var didFit: (CGFloat) -> Void = { _ in }
    var didFitPanel: (MapPanelFit) -> Void = { _ in }
    @ViewBuilder let header: () -> Header
    @ViewBuilder let content: () -> Content

    @Environment(AppModel.self) private var app
    @Environment(\.mapPanelPlace) private var place
    @State private var headerHeight: CGFloat = 0
    @State private var measured = FittedSheetMeasure()
    @State private var hasFitted = false

    private static var bottomPadding: CGFloat { 24 }

    var body: some View {
        let offersMore = offersMore
        let isFull = isExpanded && offersMore
        VStack(spacing: 0) {
            // Outside the scroll view, so dragging the header always moves the sheet
            header()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            ScrollView {
                content()
                    .padding(.bottom, Self.bottomPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        GeometryReader { geometry in
                            Color.clear.preference(key: FittedSheetMeasure.Key.self, value: FittedSheetMeasure(height: geometry.size.height))
                        }
                    }
                    .coordinateSpace(.fittedSheet)
                    .onPreferenceChange(FittedSheetMeasure.Key.self) { [$measured] in $measured.wrappedValue = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDisabled(place.isSidePanel && offersMore && !isFull)
            .id(contentID)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .onChange(of: headerHeight + restingHeight) { _, height in
            guard !hasFitted, headerHeight > 0, restingHeight > 0 else { return }
            hasFitted = true
            didFit(height)
        }
        .background {
            if isFull, !place.isSidePanel { Color(uiColor: .systemGroupedBackground).ignoresSafeArea() }
        }
        .raisedPage(isFull && place.isSidePanel)
        .environment(\.cardSurface, isFull ? .grouped : .glass)
        .steadyTextColors()
        .onChange(of: panelFit, initial: true) { _, fit in
            if let fit { didFitPanel(fit) }
        }
        .modifier(FittedDetents(isOn: place == .bottomSheet, fitted: fittedDetent, offersMore: offersMore, keepsBackgroundInteractive: keepsBackgroundInteractive, isExpanded: $isExpanded))
    }

    private var panelFit: MapPanelFit? {
        guard place.room != nil, headerHeight > 0, restingHeight > 0 else { return nil }
        return MapPanelFit(height: (headerHeight + restingHeight).rounded(.up), offersMore: offersMore)
    }

    private var restingHeight: CGFloat {
        measured.restingEnd.map { $0 + Self.bottomPadding } ?? measured.height ?? 0
    }

    private var fittedHeight: CGFloat {
        let height = (headerHeight + restingHeight).rounded(.up)
        if let room = place.room { return room.cardHeight(fitting: height > 0 ? height : nil) }
        return app.mapStore.controller.sheetHeight(fitting: height) ?? 0
    }

    private var offersMore: Bool {
        headerHeight + (measured.height ?? 0) > fittedHeight + 1
    }

    private var fittedDetent: PresentationDetent {
        let height = fittedHeight
        return height > 0 ? .height(height) : .medium
    }
}

struct FittedDetents: ViewModifier {
    let isOn: Bool
    let fitted: PresentationDetent
    let offersMore: Bool
    let keepsBackgroundInteractive: Bool
    @Binding var isExpanded: Bool

    func body(content: Content) -> some View {
        if isOn {
            content
                .presentationDetents(offersMore ? [fitted, .large] : [fitted], selection: Binding(
                    get: { isExpanded && offersMore ? .large : fitted },
                    set: { isExpanded = $0 == .large }
                ))
                .presentationBackgroundInteraction(keepsBackgroundInteractive ? .enabled(upThrough: fitted) : .automatic)
                .presentationContentInteraction(.resizes)
                .presentationDragIndicator(.visible)
        } else {
            content
        }
    }
}

extension View {
    func endsRestingSheet() -> some View {
        background {
            GeometryReader { geometry in
                Color.clear.preference(key: FittedSheetMeasure.Key.self, value: FittedSheetMeasure(restingEnd: geometry.frame(in: .fittedSheet).maxY))
            }
        }
    }
}

private struct FittedSheetMeasure: Equatable, Sendable {
    struct Key: PreferenceKey {
        static let defaultValue = FittedSheetMeasure()

        static func reduce(value: inout FittedSheetMeasure, nextValue: () -> FittedSheetMeasure) {
            let next = nextValue()
            value.height = value.height ?? next.height
            value.restingEnd = value.restingEnd ?? next.restingEnd
        }
    }

    var height: CGFloat?
    var restingEnd: CGFloat?
}

private extension CoordinateSpaceProtocol where Self == NamedCoordinateSpace {
    static var fittedSheet: NamedCoordinateSpace { .named("fitted-sheet") }
}
