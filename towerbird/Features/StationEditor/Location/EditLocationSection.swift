import MapKit
import SwiftUI

struct EditLocationSection: View {
    let draft: StationDraft
    let stationsAtLocation: Int

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @State private var pickerPlace: PickerPlace?
    @State private var isJoining = false
    @State private var joinTask: Task<Void, Never>?
    @State private var joinFailed = false
    @State private var isFillingAddress = false
    @State private var addressFill: AddressFill?

    private enum PickerPlace {
        case fullScreen, sheet
    }

    private enum AddressFill {
        case notFound, failed
    }

    var body: some View {
        let invalid = draft.invalidCoordinates
        Section {
            preview
            LabeledContent("Latitude") {
                coordinateField("e.g. 52.2297", text: Binding(get: { draft.place.point.latitude }, set: {
                    draft.setLatitude($0)
                    resetPickState()
                }), isInvalid: invalid.latitude)
            }
            LabeledContent("Longitude") {
                coordinateField("e.g. 21.0122", text: Binding(get: { draft.place.point.longitude }, set: {
                    draft.setLongitude($0)
                    resetPickState()
                }), isInvalid: invalid.longitude)
            }
            if draft.isMoved, draft.station?.location != nil {
                moveChoice
            }
            if draft.joinsExistingLocation {
                Label {
                    Text("Existing location with \(draft.place.point.joinedStationCount) stations.")
                } icon: {
                    Image(systemName: "info.circle")
                }
                .foregroundStyle(.secondary)
            }
            regionPicker
            LabeledContent("City") {
                TextField("Optional", text: Binding(get: { draft.place.city }, set: { draft.setCity($0) }))
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
            }
            LabeledContent("Address") {
                TextField("Optional", text: Binding(get: { draft.place.address }, set: { draft.setAddress($0) }))
                    .multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.words)
            }
            Button {
                Task { await fillAddress() }
            } label: {
                HStack {
                    Label("Fill In the Address", systemImage: "mappin.and.ellipse")
                    Spacer(minLength: 8)
                    if isFillingAddress {
                        ProgressView()
                    }
                }
            }
            .disabled(draft.place.point.coordinate == nil || isFillingAddress)
        } header: {
            Text("Location")
        } footer: {
            footer
        }
    }

    private var preview: some View {
        let current = draft.station?.location?.coordinate
        let moved = draft.isMoved ? draft.place.point.coordinate : nil
        return Button { pickerPlace = app.window.layout == .wide ? .sheet : .fullScreen } label: {
            PlacePreviewMap(
                current: current,
                moved: moved,
                brand: app.catalog.brand(forOperatorID: draft.operatorID)
            )
            .frame(height: 168)
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 6) {
                    if isJoining {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "map")
                    }
                    Text("Choose on Map")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glassBackground(in: .capsule)
                .padding(12)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Choose on Map"))
        .overlay(alignment: .topLeading) {
            if current != nil || moved != nil { StillMapCredits() }
        }
        .listRowInsets(EdgeInsets())
        .fullScreenCover(isPresented: isPicking(in: .fullScreen)) { picker }
        .sheet(isPresented: isPicking(in: .sheet)) {
            picker
                .editorSheetSize()
        }
    }

    private var picker: some View {
        LocationPicker(
            start: draft.place.point.coordinate ?? draft.station?.location?.coordinate,
            highlight: draft.isMoved && !draft.joinsExistingLocation ? draft.place.point.coordinate : nil,
            ownLocationID: draft.station?.location?.id,
            onPick: choose
        )
    }

    private func isPicking(in place: PickerPlace) -> Binding<Bool> {
        Binding { pickerPlace == place } set: { if !$0, pickerPlace == place { pickerPlace = nil } }
    }

    private func choose(_ pick: LocationPicker.Pick) {
        resetPickState()
        switch pick {
        case let .point(coordinate):
            withAnimation { draft.setPoint(PointDraft.rounded(coordinate)) }
        case let .existing(location) where location.id == draft.station?.location?.id:
            withAnimation { draft.returnToOwnLocation() }
        case let .existing(location):
            joinTask = Task { await join(location) }
        }
    }

    private func join(_ picked: MapLocation) async {
        isJoining = true
        let location = try? await app.records.locations.value(for: picked.id)
        guard !Task.isCancelled else { return }
        isJoining = false
        withAnimation {
            if let location {
                draft.joinLocation(location, stationCount: location.stations?.count ?? picked.stations?.count ?? 0)
            } else {
                joinFailed = true
            }
        }
    }

    private func resetPickState() {
        joinTask?.cancel()
        isJoining = false
        joinFailed = false
        addressFill = nil
    }

    private func coordinateField(_ placeholder: LocalizedStringKey, text: Binding<String>, isInvalid: Bool) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.numbersAndPunctuation)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .autocorrectionDisabled()
            .foregroundStyle(isInvalid ? Color.red : Color.primary)
    }

    private var moveChoice: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let distance = draft.moveDistance {
                Text("New position, \(Formatting.distance(distance, units: units)) away. What should move?")
                    .font(.subheadline.weight(.semibold))
            }
            Picker("What to move", selection: Binding(get: { draft.place.point.move }, set: { move in withAnimation { draft.setMove(move) } })) {
                Text("Only this station").tag(LocationMove.station)
                Text("The whole location").tag(LocationMove.location)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text(moveConsequence)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }

    private var moveConsequence: String {
        let otherStations: Int? = stationsAtLocation > 0 ? stationsAtLocation - 1 : nil
        let joins = draft.joinsExistingLocation
        switch draft.place.point.move {
        case .station where otherStations == 0:
            return joins
                ? String(localized: "This station and its photos will move to an existing location. The old location will be deleted.")
                : String(localized: "This station and its photos will move to a new location. The old location will be deleted.")
        case .station:
            return joins
                ? String(localized: "This station will move to an existing location. The other stations and the photos will stay where they are.")
                : String(localized: "This station will move to a new location. The other stations and the photos will stay where they are.")
        case .location:
            guard let otherStations, otherStations > 0 else {
                return joins
                    ? String(localized: "The location and its photos will merge with the one already there.")
                    : String(localized: "The location will move with its photos.")
            }
            return joins
                ? String(localized: "The location will merge with the one already there, with \(otherStations) other stations and the photos.")
                : String(localized: "The whole location will move, with \(otherStations) other stations and the photos.")
        }
    }

    private var regionPicker: some View {
        let countryCode = app.catalog.countryCode(of: draft.subject)
        let regions = (countryCode.map { code in app.catalog.regions.filter { $0.countryCode == code } } ?? app.catalog.regions)
            .keepingCurrent(app.catalog.region(draft.place.region.id), matching: \.id)
        return Picker(selection: Binding(
            get: { draft.place.region.id },
            set: { id in
                if let region = app.catalog.region(id) { draft.setRegion(region) }
            }
        )) {
            if draft.place.region.id == nil {
                Text("Not set").tag(Int?.none)
            }
            ForEach(regions) { region in
                Text(region.name).tag(Optional(region.id))
            }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text("Region")
                if draft.isRegionFromPoint {
                    Text("Set from the coordinates")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .pickerStyle(.menu)
    }

    @ViewBuilder
    private var footer: some View {
        let sharesPlace = stationsAtLocation > 1 && draft.staysAtPlace
        let message = draft.locationMessage
        if addressFill != nil || sharesPlace || joinFailed || draft.regionLookupFailed || message != nil {
            VStack(alignment: .leading, spacing: 6) {
                switch addressFill {
                case .notFound: Text("No address found at these coordinates.")
                case .failed: Text("Couldn't fetch the address.").foregroundStyle(.red)
                case nil: EmptyView()
                }
                if sharesPlace {
                    Text("City and address are shared by \(stationsAtLocation) stations at this location.")
                }
                if joinFailed {
                    Text("Couldn't load that location. Try again.").foregroundStyle(.red)
                }
                if draft.regionLookupFailed {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Couldn't find the region for these coordinates. Choose it from the list or try again.")
                        Spacer(minLength: 8)
                        Button("Try Again", action: draft.retryRegionLookup)
                            .font(.footnote.weight(.semibold))
                    }
                }
                if let message {
                    Text(message).foregroundStyle(.red)
                }
            }
        }
    }

    // The shared database keeps place names in the country's own language
    private var addressLocale: Locale {
        guard let code = app.catalog.countryCode(of: draft.subject) else { return .current }
        return Locale(identifier: Locale.Language(identifier: "und-\(code)").maximalIdentifier)
    }

    private func fillAddress() async {
        guard let point = draft.place.point.coordinate else { return }
        isFillingAddress = true
        addressFill = nil
        defer { isFillingAddress = false }
        let placemark: CLPlacemark?
        do {
            let location = CLLocation(latitude: point.latitude, longitude: point.longitude)
            placemark = try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: addressLocale).first
        } catch let error as CLError where error.code == .geocodeFoundNoResult {
            placemark = nil
        } catch {
            withAnimation { addressFill = .failed }
            return
        }
        guard let current = draft.place.point.coordinate, current.isSame(as: point) else { return }
        guard let found = placemark.map(Self.address(of:)), found.city != nil || found.address != nil else {
            withAnimation { addressFill = .notFound }
            return
        }
        draft.fillAddress(city: found.city, address: found.address)
    }

    // A village without street names numbers its houses after the village itself
    private static func address(of placemark: CLPlacemark) -> (city: String?, address: String?) {
        let city = placemark.locality?.nonBlankValue
        let number = placemark.subThoroughfare?.nonBlankValue
        let street = placemark.thoroughfare?.nonBlankValue ?? (number == nil ? nil : city)
        let line = [street, number].compactMap { $0 }.joined(separator: " ")
        let name = placemark.name?.nonBlankValue.flatMap { $0 == city ? nil : $0 }
        return (city, line.isEmpty ? name : line)
    }
}
