import MapKit
import SwiftUI

struct LocationPicker: View {
    enum Pick {
        case point(CLLocationCoordinate2D)
        case existing(MapLocation)
    }

    let start: CLLocationCoordinate2D?
    let highlight: CLLocationCoordinate2D?
    let ownLocationID: Int?
    let onPick: (Pick) -> Void

    @Environment(AppModel.self) private var app
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var pick: Pick?
    @State private var camera = PlacePickerMap.Camera()
    @State private var loader: AreaLoader<MapFilters, [MapLocation]>?

    private static let startSpan: CLLocationDistance = 800
    private static let pinLimit = 500
    // Below the location button
    private static let compassTop: CGFloat = 68
    private static let everyStatus: MapFilters = {
        var filters = MapFilters()
        filters.statuses = []
        return filters
    }()

    private var locations: [MapLocation] { loader?.shown?.answer ?? [] }

    var body: some View {
        NavigationStack {
            PlacePickerMap(
                basemap: basemap,
                start: start.map { MKCoordinateRegion(center: $0, latitudinalMeters: Self.startSpan, longitudinalMeters: Self.startSpan) } ?? app.mapStore.controller.region,
                camera: camera,
                pins: pins,
                markedPoint: markedPoint,
                markedLabel: String(localized: "New location"),
                showsUserLocation: app.location.isGranted,
                compassTop: Self.compassTop,
                regionDidChange: { locationLoader.load(BBox(region: $0), query: Self.everyStatus, after: InputPause.mapMove) },
                tapped: { pinID, coordinate in
                    pick = locations.first { $0.id == pinID }.map(Pick.existing) ?? .point(coordinate)
                }
            )
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .topTrailing) {
                if !app.location.isDenied {
                    Button {
                        app.location.start()
                        camera.showUser()
                    } label: {
                        Image(systemName: "location")
                            .font(.body.weight(.medium))
                            .frame(width: 44, height: 44)
                            .contentShape(.circle)
                    }
                    .buttonStyle(.plain)
                    .glassBackground(in: .circle, interactive: true)
                    .padding(16)
                    .accessibilityLabel("Show my location")
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    MapCreditsLine(credit: basemap.credit, isDark: basemap.isDark)
                        .padding(.horizontal, 16)
                    hintLabel
                        .frame(maxWidth: .infinity)
                }
            }
            .onDisappear { loader?.cancel() }
            .navigationTitle("Place the Station")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") {
                        if let pick { onPick(pick) }
                        dismiss()
                    }
                    .disabled(pick == nil)
                }
            }
        }
    }

    private var hintLabel: some View {
        Text(hint)
            .font(.subheadline.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .glassBackground(in: .capsule)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .animation(.snappy, value: hint)
    }

    private var basemap: MapBasemap {
        settings.basemap(in: colorScheme)
    }

    private var pins: [PlacePickerMap.Pin] {
        locations.map { location in
            let look = MarkerLook(stations: location.stations ?? []) { app.catalog.brand(forOperatorID: $0) }
            return .init(id: location.id, latitude: location.coordinate.latitude, longitude: location.coordinate.longitude, image: look.dot(isSelected: pickedLocationID == location.id), label: .commaJoined(titleParts(of: location)))
        }
    }

    private var pickedLocationID: Int? {
        guard case let .existing(location) = pick else { return nil }
        return location.id
    }

    private var markedPoint: CLLocationCoordinate2D? {
        switch pick {
        case let .point(coordinate): coordinate
        case .existing: nil
        case nil: highlight
        }
    }

    private var hint: String {
        switch pick {
        case nil where loader?.error != nil:
            return String(localized: "Couldn't load the locations here. Tap the map to place a new point.")
        case nil:
            return String(localized: "Tap the map, or tap a pin to join that location")
        case let .point(coordinate):
            return [String(localized: "New location"), Formatting.coordinate(coordinate, decimals: 6)].joined(separator: "\n")
        case let .existing(location) where location.id == ownLocationID:
            return String(localized: "Current location")
        case let .existing(location):
            return titleParts(of: location).joined(separator: "\n")
        }
    }

    private func titleParts(of location: MapLocation) -> [String] {
        [location.addressTitle ?? Location.numberedTitle(location.id), String(localized: "\(location.stations?.count ?? 0) stations")]
    }

    private var locationLoader: AreaLoader<MapFilters, [MapLocation]> {
        if let loader { return loader }
        let service = app.service
        let made = AreaLoader<MapFilters, [MapLocation]>(limit: { _ in Self.pinLimit }) { box, filters in
            let page = try await service.mapLocations(bbox: box, filters: filters, bandIDs: [], limit: Self.pinLimit)
            return .init(answer: page.data, rows: page.data.count, total: page.paging?.total)
        }
        loader = made
        return made
    }
}
