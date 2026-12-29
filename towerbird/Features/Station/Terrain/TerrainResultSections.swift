import SwiftUI

struct TerrainResultSections: View {
    let result: TerrainResult
    let isAbandoned: Bool
    @Binding var selectedDistance: Double?
    let retry: () -> Void

    @Environment(\.unitSystem) private var units

    var body: some View {
        Section {
            TerrainVerdictHeader(result: result, isAbandoned: isAbandoned)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
        }
        Section {
            VStack(alignment: .leading, spacing: 10) {
                TerrainReadout(sample: TerrainChart.sample(near: selectedDistance, in: result.samples, units: units))
                TerrainChart(samples: result.samples, units: units, selectedDistance: $selectedDistance)
                    .frame(height: 230)
            }
            .padding(.vertical, 6)
        }
        Section {
            LabeledContent("Distance", value: Formatting.distance(result.distanceMeters, units: units))
            LabeledContent("Azimuth", value: "\(result.bearingDegrees)°")
            if let obstacle = result.obstacleDistanceMeters {
                LabeledContent("First obstacle", value: Formatting.distance(obstacle, units: units))
            }
            LabeledContent("Path loss", value: "\(result.pathLossDb.formatted(.number.precision(.fractionLength(1)))) dB")
            LabeledContent("Reference field strength (1 kW ERP)", value: "\(result.referenceFieldStrengthDbuvm.formatted(.number.precision(.fractionLength(1)))) dBµV/m")
        }
        .monospacedDigit()
        if isAbandoned {
            Section {
                Button("Try Again", action: retry)
            } footer: {
                Text("The server is taking too long. Try again in a moment.")
            }
        }
        let warnings = (result.warnings ?? []).compactMap(\.message)
        if !warnings.isEmpty {
            Section {
                ForEach(warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private extension TerrainResult.Warning {
    var message: String? {
        switch self {
        case .emfReportUnavailable: String(localized: "No EMF report is available for this station, so the antenna data may be less precise.")
        case .emfReportUnreadable: String(localized: "The station's EMF report couldn't be read.")
        case .antennaFromPermit: String(localized: "The antenna comes from the permits because no report could be read.")
        case .antennaFromSharedNetwork: String(localized: "The antenna comes from a network-sharing partner's station at the same location.")
        case .outsideMainBeam: String(localized: "The receiver is more than 60° off the antenna's azimuth.")
        case .surfaceDataUnavailable: String(localized: "Building and vegetation heights aren't available along this path.")
        case .surfaceDataIncomplete: String(localized: "Building and vegetation heights are incomplete along this path.")
        case .terrainDataIncomplete: String(localized: "Terrain heights are incomplete along this path.")
        case .elevationDataStale: String(localized: "The elevation data may be out of date.")
        case .other: nil
        }
    }
}
