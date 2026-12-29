import CoreLocation
import SwiftUI

struct PlaceCoordinatesLine: View {
    let coordinate: CLLocationCoordinate2D
    var isApproximate = false

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @Environment(\.coordinateFormat) private var coordinateFormat
    @State private var copied = false

    var body: some View {
        let formatted = coordinateFormat.format(coordinate)
        let accuracy = max(app.location.location?.horizontalAccuracy ?? 0, 0)
        let distance = app.location.distance(to: coordinate)
            .flatMap { $0 > accuracy ? String(localized: "\(Formatting.distance($0, units: units)) away") : nil }

        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Menu {
                copyButton("Copy in Decimal Degrees", value: Formatting.rawCoordinate(coordinate))
                copyButton("Copy in Degrees, Minutes, Seconds", value: Formatting.dmsCoordinate(coordinate))
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if copied {
                        Text("Copied")
                    } else {
                        Text(verbatim: isApproximate ? "≈ \(formatted)" : formatted)
                            .font(.subheadline.monospaced())
                    }
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.footnote)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(String.coordinatesLabel)
            .accessibilityValue(accessibilityValue(of: formatted))
            if let distance {
                Text(verbatim: distance)
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .copiedFeedback($copied)
    }

    private func accessibilityValue(of formatted: String) -> String {
        if copied { return String(localized: "Copied") }
        if isApproximate { return String(localized: "Approximately \(formatted)") }
        return formatted
    }

    private func copyButton(_ title: LocalizedStringKey, value: String) -> some View {
        Button {
            UIPasteboard.general.string = value
            withAnimation(.snappy) { copied = true }
        } label: {
            Text(title)
            Text(verbatim: value)
        }
    }
}
