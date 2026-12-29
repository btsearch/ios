import SwiftUI

struct StationCompactSheet: View {
    let focus: StationFocus
    let pin: MapPin?
    let model: StationDetailModel
    let fitHeight: (CGFloat) -> Void
    let expand: () -> Void
    let back: (() -> Void)?
    let close: () -> Void

    @Environment(AppModel.self) private var app
    @State private var height: CGFloat = 0
    @State private var actionError: String?

    private static let placeholderHeading = PlaceHeading(title: "Placeholder place", address: "Placeholder street address")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let location = shownLocation, let station = location.stations?.first(where: { $0.id == focus.stationID }) {
                card(station, at: location)
            } else {
                placeholder
            }
        }
        .padding(.bottom, 20)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy, value: shownLocation != nil)
        .task { await load() }
        .fitsSheet(height > 0 ? height : nil, fitHeight: fitHeight)
        .errorAlert($actionError)
    }

    private var isAddingToList: Binding<Bool> {
        Bindable(model.following).isAddingToListOnCard
    }

    private var shownLocation: Location? {
        model.location.value ?? app.records.locations.cachedValue(for: focus.locationID)
    }

    private var pinnedStatus: StationStatus? {
        guard let pin, pin.stationIDs == [focus.stationID] else { return nil }
        return pin.ring.status
    }

    private func card(_ station: Station, at location: Location) -> some View {
        let chips = StationBandChips.chips(for: station) { app.catalog.band($0) }
        return VStack(alignment: .leading, spacing: 0) {
            header(station, at: location)
                .padding(.bottom, 16)
            actions(station, at: location)
                .padding(.horizontal, 16)
            if !chips.isEmpty {
                bandRow(chips)
                    .padding(.top, 16)
            }
        }
    }

    private func header(_ station: Station, at location: Location) -> some View {
        sheetHeader {
            VStack(alignment: .leading, spacing: 6) {
                identity(station, at: location)
                place(app.catalog.placeLookup.heading(of: location) ?? pin?.heading, status: .flagged(station))
                PlaceCoordinatesLine(coordinate: location.coordinate)
            }
        }
    }

    private func sheetHeader<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if let back {
                SheetCircleButton.back(back)
            }
            content()
            Spacer(minLength: 0)
            SheetCircleButton.close(close)
        }
        .padding(.leading, 20)
        .padding(.trailing, 14)
        .padding(.top, 18)
    }

    private func identity(_ station: Station, at location: Location) -> some View {
        let stations = location.stations ?? []
        return HStack(alignment: .stationIDLine, spacing: 6) {
            Button(action: expand) {
                StationIdentityLabel(
                    brand: app.catalog.brand(forOperatorID: station.operatorId),
                    operatorName: app.catalog.operatorName(for: station),
                    networkCode: app.catalog.networkCode(of: station),
                    displayID: station.displayID,
                    isConfirmed: station.isConfirmed,
                    size: .card
                )
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the station.")
            // Inside the button above, the badge would lose its taps
            if let badge = VirtualStationBadge(station, among: stations, catalog: app.catalog, openHost: { openHost($0, among: stations) }) {
                badge
                    .fixedSize()
            }
        }
    }

    @ViewBuilder
    private func place(_ heading: PlaceHeading?, status: StatusLabel?) -> some View {
        if let heading {
            VStack(alignment: .leading, spacing: 1) {
                PlaceStatusText(place: heading.titleText(font: .subheadline.weight(.semibold), regionFont: .subheadline), status: status)
                    .lineLimit(3)
                if let address = heading.address {
                    Text(verbatim: address)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        } else if let status {
            StationStatusBadge(label: status)
        }
    }

    @ViewBuilder
    private func actions(_ station: Station, at location: Location) -> some View {
        let page = app.server.stationPage(station.id)
        let subject = Text(verbatim: app.catalog.title(for: station))
        if app.catalog.shownSightings(of: station) == nil {
            PlaceActions(coordinate: location.coordinate, share: .link(page, subject: subject)) {
                StationAccountButtons(following: model.following, isAddingToList: isAddingToList, failed: { actionError = $0 }) { action in
                    Label(action.title, systemImage: action.systemImage)
                }
            }
        } else {
            PlaceActions(coordinate: location.coordinate, share: .hidden, titleLines: 2) {
                CoverageActionButton(place: .station(id: station.id, locationID: location.id))
                ShareLink(item: page, subject: subject) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                if app.auth.isSignedIn {
                    StationAccountMenu(following: model.following, isAddingToList: isAddingToList, failed: { actionError = $0 }) {
                        Label("More", systemImage: "ellipsis")
                    }
                }
            }
        }
    }

    private func bandRow(_ chips: [BandLabel]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                BandButton(isSelected: focus.band == nil, select: { app.mapStore.selectBand(nil) }) {
                    Text("All")
                        .font(.subheadline.weight(.semibold))
                }
                ForEach(chips, id: \.key) { chip in
                    BandButton(isSelected: focus.band == chip.key, select: { app.mapStore.selectBand(chip.key) }) {
                        BandText(generation: chip.generation, label: chip.label, code: chip.code, size: .large)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bands")
        .sensoryFeedback(.selection, trigger: focus.band)
    }

    @ViewBuilder
    private var placeholder: some View {
        if case .loading = model.location {
            skeleton
        } else {
            VStack(alignment: .leading, spacing: 12) {
                sheetHeader { EmptyView() }
                SheetLoadFailure(title: "Couldn't Load Station", message: model.location.failureMessage) { await load() }
                    .padding(.horizontal, 20)
            }
        }
    }

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 0) {
            sheetHeader {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(.quaternary)
                            .frame(width: 44, height: 44)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: "Operator")
                                .font(.subheadline.weight(.medium))
                            Text(verbatim: "000000")
                                .font(.title2.bold())
                        }
                        .lineLimit(1)
                    }
                    place(pin?.heading ?? Self.placeholderHeading, status: pinnedStatus.map { StatusLabel($0) })
                    Text(verbatim: "00.00000, 00.00000")
                        .font(.subheadline.monospaced())
                        .lineLimit(1)
                }
                .redacted(reason: .placeholder)
                .accessibilityHidden(true)
            }
            .padding(.bottom, 16)
            skeletonActions
                .padding(.horizontal, 16)
        }
    }

    private var skeletonActions: some View {
        PlaceActionStack {
            skeletonAction("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
            skeletonAction("Share", systemImage: "square.and.arrow.up")
            ForEach(StationAccountAction.offered(in: app), id: \.self) { action in
                skeletonAction(action.title, systemImage: action.systemImage)
            }
        }
        .labelStyle(PlaceActionLabelStyle())
        .redacted(reason: .placeholder)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func skeletonAction(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Button {} label: {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(PlaceActionButtonStyle(isProminent: false))
    }

    private func openHost(_ hostID: Int, among stations: [Station]) {
        if stations.contains(where: { $0.id == hostID }) {
            app.mapStore.openStation(hostID, at: focus.locationID, from: focus.origin)
        } else {
            app.push(.station(.database(hostID)))
        }
    }

    private func load() async {
        await model.loadLocation(records: app.records)
    }
}
