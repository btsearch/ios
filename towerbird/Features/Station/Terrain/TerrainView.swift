import MapKit
import SwiftUI

struct TerrainRoute: Hashable {
    let target: StationTarget
    let latitude: Double
    let longitude: Double
    let receiverBounds: BBox?

    init?(target: StationTarget, coordinate: CLLocationCoordinate2D?, receiverBounds: BBox?) {
        guard let coordinate else { return nil }
        self.target = target
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        self.receiverBounds = receiverBounds
    }

    var stationCoordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

struct TerrainView: View {
    let stationCoordinate: CLLocationCoordinate2D
    let receiverBounds: BBox?

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @State private var model: TerrainModel
    @State private var usesCurrentLocation = true
    @State private var pickedPoint: CLLocationCoordinate2D?
    @State private var heightMeters = 1.5
    @State private var antennaKey: String?
    @State private var attempt = 0
    @State private var isPickingPoint = false
    @State private var selectedDistance: Double?

    private static let heights: [Double] = [1.5, 3, 5, 10, 15, 20, 30, 50]

    init(route: TerrainRoute) {
        stationCoordinate = route.stationCoordinate
        receiverBounds = route.receiverBounds
        _model = State(initialValue: TerrainModel(target: route.target))
    }

    private var isOutsideBounds: Bool {
        guard let bounds = receiverBounds, let location = app.location.coordinate else { return false }
        return !bounds.contains(location)
    }

    private var receiver: CLLocationCoordinate2D? {
        usesCurrentLocation && !isOutsideBounds ? app.location.coordinate : pickedPoint
    }

    private var request: TerrainModel.Request? {
        guard let receiver else { return nil }
        return TerrainModel.Request(
            latitude: Self.snapped(receiver.latitude),
            longitude: Self.snapped(receiver.longitude),
            height: heightMeters,
            antennaKey: antennaKey,
            attempt: attempt
        )
    }

    private var current: TerrainModel.Calculation? { model.current(for: request) }

    var body: some View {
        List {
            status

            Section("Receiver") {
                Picker("Point", selection: $usesCurrentLocation) {
                    if !isOutsideBounds {
                        Text("My location").tag(true)
                    }
                    Text("Point on map").tag(false)
                }
                .pickerStyle(.menu)
                if !usesCurrentLocation || isOutsideBounds {
                    Button(pickedPoint == nil ? "Pick on Map" : "Change Point") { isPickingPoint = true }
                }
                Picker("Height", selection: $heightMeters) {
                    ForEach(Self.heights, id: \.self) { height in
                        Text(Formatting.height(height, units: units, fractionDigits: 0...1)).tag(height)
                    }
                }
                .pickerStyle(.menu)
            }

            if !model.candidates.isEmpty {
                Section {
                    Picker("Antenna", selection: $antennaKey) {
                        Text("Automatic").tag(String?.none)
                        ForEach(model.candidates) { antenna in
                            Text(antenna.title).tag(Optional(antenna.key))
                        }
                    }
                    .pickerStyle(.menu)
                    if let height = current?.profile?.antenna?.heightMeters {
                        LabeledContent("Antenna height", value: Formatting.height(height, units: units, fractionDigits: 0...1))
                    }
                } footer: {
                    if let report = current?.profile?.report {
                        if let measuredOn = report.measuredOn {
                            Text("Antenna data from the EMF report of \(Self.reportDate(measuredOn)).")
                        } else {
                            Text("Antenna data from the EMF report.")
                        }
                    }
                }
            }
        }
        .navigationTitle("Terrain Profile")
        .navigationBarTitleDisplayMode(.inline)
        .task { app.location.start() }
        .task(id: request) {
            selectedDistance = nil
            guard let request else { return }
            await model.calculate(request, service: app.service)
        }
        .onChange(of: isOutsideBounds, initial: true) { _, outside in
            if outside { usesCurrentLocation = false }
        }
        .sheet(isPresented: $isPickingPoint) {
            ReceiverPicker(stationCoordinate: stationCoordinate, point: pickedPoint ?? app.location.coordinate) { point in
                pickedPoint = point
                usesCurrentLocation = false
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        if receiver == nil {
            Section {
                ContentUnavailableView {
                    Label("Place the Receiver", systemImage: "location")
                } description: {
                    Text(receiverHint)
                } actions: {
                    // A default-style button in a list row's content never fires
                    Button("Pick on Map") { isPickingPoint = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        } else if let result = current?.profile?.result {
            TerrainResultSections(result: result, isAbandoned: current?.isAbandoned == true, selectedDistance: $selectedDistance) { attempt += 1 }
        } else if let failure = current?.profile?.failure {
            problem("Can't Calculate the Profile", message: failure.message ?? Self.failureText(failure.reason), retries: false)
        } else if let errorMessage = current?.errorMessage {
            problem("Couldn't Calculate the Profile", message: errorMessage, retries: true)
        } else if let abandoned = current, abandoned.isAbandoned {
            let message = abandoned.profile?.isFinished == false
                ? String(localized: "The server is taking too long. Try again in a moment.")
                : Self.failureText(nil)
            problem("Can't Calculate the Profile", message: message, retries: true)
        } else {
            Section {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Calculating the profile…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
    }

    private var receiverHint: String {
        if isOutsideBounds { return String(localized: "Your location is outside the area profiles can be calculated for. Pick a point on the map instead.") }
        if app.location.isDenied { return String(localized: "Location access is off. Pick a point on the map.") }
        return String(localized: "Finding your location. You can also pick a point on the map.")
    }

    private func problem(_ title: LocalizedStringKey, message: String, retries: Bool) -> some View {
        Section {
            ContentUnavailableView {
                Label(title, systemImage: "mountain.2")
            } description: {
                Text(message)
            } actions: {
                if retries {
                    Button("Try Again") { attempt += 1 }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private static func failureText(_ reason: String?) -> String {
        switch reason {
        case "antennaDataUnavailable", "antennaNotFound": String(localized: "No usable antenna height and frequency data for this station.")
        case "elevationDataUnavailable": String(localized: "Elevation data isn't available for this area.")
        default: String(localized: "The server couldn't calculate this profile.")
        }
    }

    // About 11 m, so GPS drift doesn't start a new calculation
    private static func snapped(_ degrees: Double) -> Double {
        (degrees * 10_000).rounded() / 10_000
    }

    private static func reportDate(_ raw: String) -> String {
        APIDate.day(raw)?.formatted(date: .abbreviated, time: .omitted) ?? raw
    }
}
