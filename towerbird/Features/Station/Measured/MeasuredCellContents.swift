import CoreLocation
import SwiftUI

struct MeasuredCellContents: View {
    private struct CarrierRequest: Hashable {
        let query: MeasuredCellsQuery
        let accountRevision: Int
    }

    let cell: MeasuredCell
    let owner: MeasuredCellOwner
    let azimuth: Azimuth?
    let databaseCell: Cell?
    let station: CLLocationCoordinate2D?
    let metric: CoverageMetric
    let isDark: Bool
    var pickMetric: ((CoverageMetric) -> Void)?
    var showsPhysicalID = true

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @State private var loadedCarriers: (request: CarrierRequest, sets: [CarrierSet])?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let geometry = cell.geometry {
                signalCard(geometry)
                MeasuredCard {
                    coverageRows(geometry)
                } header: {
                    cardTitle("Coverage")
                }
                MeasuredCard {
                    measurementRows
                } header: {
                    cardTitle("Measurements")
                }
            } else {
                MeasuredCard {
                    measurementRows
                    physicalIDRow
                }
            }
            if let aggregation = CarrierAggregation(of: cell, in: carrierSets, owner: owner, band: app.catalog.band) {
                CarrierAggregationCard(aggregation: aggregation)
                    .transition(.opacity)
            }
            notes
        }
        .task(id: carrierRequest) { await loadCarriers() }
    }

    private var carrierRequest: CarrierRequest {
        CarrierRequest(query: owner.query, accountRevision: app.records.accountRevision)
    }

    private var carrierSets: [CarrierSet] {
        if let loadedCarriers, loadedCarriers.request == carrierRequest { return loadedCarriers.sets }
        return app.records.carrierSets.cachedValue(for: owner.query) ?? []
    }

    private func loadCarriers() async {
        let request = carrierRequest
        guard let sets = try? await app.records.carrierSets.value(for: request.query), !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.2)) { loadedCarriers = (request, sets) }
    }

    @ViewBuilder
    private func signalCard(_ geometry: MeasuredCell.Geometry) -> some View {
        let signal = SignalByDistance(geometry.levelByDistance, metric: metric, rat: cell.rat)
        let hasMeans = geometry.meanRsrqDb != nil || geometry.meanSinrDb != nil
        if signal != nil || hasMeans {
            MeasuredCard {
                if let rsrq = geometry.meanRsrqDb {
                    MeasuredValueRow(label: Text("Mean RSRQ"), value: Self.decibels(rsrq))
                }
                if let sinr = geometry.meanSinrDb {
                    MeasuredValueRow(label: Text("Mean SINR"), value: Self.decibels(sinr))
                }
            } header: {
                if let signal {
                    MeasuredSignalHeader {
                        signalTitle(offersSinr: geometry.levelByDistance.contains { $0.meanSinrDb != nil })
                    } chart: {
                        SignalByDistanceView(signal: signal, isDark: isDark)
                    }
                    if hasMeans { Divider() }
                }
            }
        }
    }

    @ViewBuilder
    private func signalTitle(offersSinr: Bool) -> some View {
        let title = MeasuredCardTitle("Signal by distance")
        if let pickMetric, offersSinr {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    title
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    MetricPicker(rat: cell.rat, metric: metric, pick: pickMetric)
                }
                VStack(alignment: .leading, spacing: 8) {
                    title
                    MetricPicker(rat: cell.rat, metric: metric, pick: pickMetric)
                }
            }
        } else {
            title
        }
    }

    private func cardTitle(_ title: LocalizedStringKey) -> some View {
        MeasuredCardTitle(title)
            .padding(.horizontal, 16)
            .padding(.top, 14)
    }

    @ViewBuilder
    private func coverageRows(_ geometry: MeasuredCell.Geometry) -> some View {
        MeasuredValueRow(
            label: Text("Direction"),
            value: direction(geometry),
            difference: geometry.pointsAway(from: azimuth, station: station) ? String(localized: "Measurements point another way") : nil
        )
        physicalIDRow
        MeasuredValueRow(
            label: Text("Measured reach"),
            value: Formatting.distance(Double(geometry.reachMeters), units: units),
            hint: String(localized: "95% of the places where this cell served phones are within this distance of the station")
        )
        if let reach = geometry.reachByTimingAdvanceMeters {
            MeasuredValueRow(
                label: Text("Reach from TA"),
                value: Formatting.distance(Double(reach), units: units),
                hint: String(localized: "How far the cell answered phones, wherever people measured")
            )
        }
    }

    @ViewBuilder
    private var physicalIDRow: some View {
        if showsPhysicalID, let measured = cell.physicalID(unlike: databaseCell) {
            MeasuredValueRow(
                label: Text(verbatim: cell.rat.physicalIDField.label),
                value: String(measured),
                difference: databaseCell?.physicalID.map { String(localized: "The database has \(String($0))") }
            )
        }
    }

    @ViewBuilder
    private var measurementRows: some View {
        MeasuredValueRow(label: Text("People"), value: cell.personCount.formatted())
        MeasuredValueRow(label: Text("Readings"), value: String(localized: "\(cell.sampleCount.formatted()) in \(cell.squareCount) places"))
        if let dates = cell.sightings.dateRange {
            MeasuredValueRow(label: Text("Dates"), value: dates)
        }
        if let bandwidth = cell.bandwidthKhz {
            MeasuredValueRow(
                label: Text(verbatim: String(localized: "measured-bandwidth", defaultValue: "Bandwidth")),
                value: "\((Double(bandwidth) / 1000).formatted(.number.precision(.fractionLength(0...1)))) MHz"
            )
        }
        if cell.rat == .lte, cell.supportsEndc == true {
            MeasuredValueRow(label: Text(verbatim: "EN-DC"), value: String(localized: "Supported"), hint: String(localized: "The cell offers 5G NSA"))
        }
    }

    @ViewBuilder
    private var notes: some View {
        let isTooLittle = cell.geometry == nil
        if isTooLittle || cell.waitsForSecondPerson || cell.hasUnconfirmedValues {
            VStack(alignment: .leading, spacing: 6) {
                if isTooLittle { Text("Not enough measurements to work out the direction and reach.") }
                if cell.waitsForSecondPerson { Text("You'll see more values once a second person measures this cell.") }
                if cell.hasUnconfirmedValues { Text("Some values aren't confirmed yet.") }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
        }
    }

    private func direction(_ geometry: MeasuredCell.Geometry) -> String {
        let spread = "\(Int(geometry.spreadDegrees.rounded()))°"
        return "\(Azimuth(geometry.bearingDegrees).degreesLabel), \(String(localized: "spread \(spread)"))"
    }

    private static func decibels(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1)))) dB"
    }
}
