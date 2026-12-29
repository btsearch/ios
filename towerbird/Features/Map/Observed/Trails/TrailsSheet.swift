import SwiftUI

struct TrailsSheet: View {
    let isDark: Bool
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.mapPanelPlace) private var place
    @State private var contentHeight: CGFloat?

    private static let fallbackHeight: CGFloat = 260

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SheetTitleBar(title: {
                    Text("Trails")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                }, close: close)
                if let content = app.mapStore.observed.trails.content {
                    details(content)
                }
            }
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0.rounded(.up) }
        }
        .scrollBounceBehavior(.basedOnSize)
        .onChange(of: contentHeight) { _, height in
            if place != .bottomSheet, let height { app.mapStore.panelContent(.tool(.trails), didFit: MapPanelFit(height: height)) }
        }
        .modifier(TrailsDetents(isOn: place == .bottomSheet, height: contentHeight ?? Self.fallbackHeight))
    }

    @ViewBuilder
    private func details(_ content: TrailsContent) -> some View {
        switch content {
        case let .gap(gap):
            note(gap == .noNetworks ? "No trails here yet" : ObservedLayers.privateCountriesNote)
                .padding(.horizontal, 20)
        case let .legend(legend):
            networks(legend)
            ownTrailsRow(legend)
            VStack(alignment: .leading, spacing: 8) {
                legendBody(legend)
            }
            .padding(.horizontal, 20)
            .padding(.top, legend.networks.count > 1 || hasOwnTrailsRow(legend) ? 16 : 0)
        }
    }

    private func offersSignInAgain(_ legend: TrailsLegend) -> Bool {
        legend.myTrailsSwitch == nil && !legend.isPrivate && app.mapStore.observed.layers.asksToSignInAgain
    }

    private func hasOwnTrailsRow(_ legend: TrailsLegend) -> Bool {
        legend.myTrailsSwitch != nil || offersSignInAgain(legend)
    }

    @ViewBuilder
    private func ownTrailsRow(_ legend: TrailsLegend) -> some View {
        if let isOn = legend.myTrailsSwitch {
            let observed = app.mapStore.observed
            Toggle("My trails", isOn: Binding(get: { isOn }, set: { observed.setMyTrailsShown($0) }))
                .filledRow()
                .padding(.horizontal, 16)
                .padding(.top, legend.networks.count > 1 ? 12 : 0)
        } else if offersSignInAgain(legend) {
            SignInAgainOffer()
                .padding(.horizontal, 20)
                .padding(.top, legend.networks.count > 1 ? 12 : 0)
        }
    }

    @ViewBuilder
    private func networks(_ legend: TrailsLegend) -> some View {
        if legend.networks.count > 1 {
            let trails = app.mapStore.observed.trails
            NetworkPicker(
                tabs: legend.networks.map { .init(id: $0.id, name: $0.name, brand: app.catalog.brand(forOperatorID: $0.id)) },
                selection: Binding(get: { legend.shown.id }, set: { trails.pickNetwork($0) })
            )
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private func legendBody(_ legend: TrailsLegend) -> some View {
        switch legend.note {
        case .zoomedOut:
            note("Zoom in to see trails")
        case .isPrivate:
            note("This country doesn't share measurements publicly, so there are no trails to show.")
        case .failed:
            SheetRetryRow(title: "Couldn't load trails") { app.mapStore.observed.trails.retry() }
        case .noneHere:
            if legend.isMine {
                note("You haven't measured the \(legend.shown.name) network here yet")
            } else {
                note("Nobody has measured the \(legend.shown.name) network here yet")
            }
        case nil:
            if legend.isMine {
                readingsLegend
                note("Stops and trip ends included. Only you can see your trails.")
                    .padding(.top, 4)
            } else {
                levelLegend(legend.levelRows)
                note("The color shows the signal level that 9 in 10 measurements reach in a place.")
                    .padding(.top, 4)
            }
        }
    }

    private var readingsLegend: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(Text("Your measurements").fontWeight(.semibold)) \(Text("(readings)").foregroundStyle(.secondary))")
                .font(.subheadline)
            TrailReadingSwatches(height: 12, isDark: isDark)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    private func levelLegend(_ rows: [[Rat]]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(Text("Signal").fontWeight(.semibold)) \(Text(verbatim: "(dBm)").foregroundStyle(.secondary))")
                .font(.subheadline)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow {
                    Color.clear
                        .gridCellUnsizedAxes([.horizontal, .vertical])
                    TrailSwatches(height: 12, isDark: isDark)
                }
                ForEach(rows, id: \.self) { row in
                    GridRow {
                        Text(verbatim: row.map(\.name).joined(separator: ", "))
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize()
                        TrailCutValues(rat: row[0])
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func note(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct TrailsDetents: ViewModifier {
    let isOn: Bool
    let height: CGFloat

    func body(content: Content) -> some View {
        if isOn {
            content
                .presentationDetents([.height(height)])
                .presentationBackgroundInteraction(.enabled)
                .presentationDragIndicator(.visible)
        } else {
            content
        }
    }
}
